using System.Text.RegularExpressions;

namespace TaskBaton.Core;

/// <summary>
/// Derives a short, human-readable task title without calling a model. The first meaningful
/// line of the request is used; front matter, markdown markers and excess whitespace are removed.
/// </summary>
public static class TaskTitleGenerator
{
    public const int MaxLength = 60;

    public static string FromText(string? text, string fallback = "New task")
    {
        if (string.IsNullOrWhiteSpace(text)) return fallback;
        var normalized = text.Replace("\r\n", "\n").Replace('\r', '\n').Trim();
        var lines = normalized.Split('\n');
        var start = 0;
        if (lines.Length > 0 && lines[0].Trim() == "---")
        {
            var close = Array.FindIndex(lines, 1, line => line.Trim() == "---");
            if (close > 0) start = close + 1;
        }
        for (var index = start; index < lines.Length; index++)
        {
            var line = lines[index].Trim();
            if (line.Length == 0 || line is "---") continue;
            if (Regex.IsMatch(line, @"^[a-z_]+:\s*\S", RegexOptions.IgnoreCase)) continue;
            line = line.TrimStart('#', '>', '-', '*', '+').Trim();
            if (line.Length == 0) continue;
            line = Regex.Replace(line, @"\s+", " ");
            return line.Length > MaxLength ? line[..(MaxLength - 1)] + "…" : line;
        }
        return fallback;
    }

    public static string FromFile(string? path, string fallback = "New task")
    {
        if (string.IsNullOrWhiteSpace(path) || !File.Exists(path)) return fallback;
        try
        {
            using var reader = new StreamReader(path);
            var buffer = new char[4096];
            return FromText(new string(buffer, 0, reader.ReadBlock(buffer, 0, buffer.Length)), fallback);
        }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException)
        {
            return fallback;
        }
    }

    public static string Normalize(string? title) =>
        Regex.Replace((title ?? "").Trim(), @"\s+", " ");
}

public sealed partial class RelayService
{
    /// <summary>Renames a task. Titles are unique per route (requester → recipient), not globally.</summary>
    public TaskView RenameTask(string taskId, string title)
    {
        var value = TaskTitleGenerator.Normalize(title);
        if (value.Length == 0) throw new RelayException("task_title_required", "任务标题不能为空。");
        if (value.Length > 80) throw new RelayException("task_title_too_long", "任务标题最多 80 个字符。");
        store.Write(s =>
        {
            var task = s.Task(taskId);
            var duplicate = s.Query("SELECT json FROM tasks", row => RelayJson.Read<TaskRecord>(row.GetString(0)))
                .FirstOrDefault(other => other.TaskId != taskId && SameRoute(other, task) &&
                    string.Equals(VisibleTitle(other), value, StringComparison.OrdinalIgnoreCase));
            if (duplicate is not null)
                throw new RelayException("task_title_duplicate",
                    $"同一路线已有同名任务“{duplicate.Title}”（{duplicate.TaskId[..8]}）；不同路线可以重名。");
            task.Title = value;
            s.Save(task);
            s.Event(task, "task.renamed", "operator", Now, value);
            return true;
        });
        return Status(taskId);
    }

    /// <summary>Assigns a generated title, adding a numeric suffix instead of rejecting the task.</summary>
    private string UniqueInitialTitle(StoreSession s, TaskRecord task, string? seed)
    {
        var fallback = TaskTitleGenerator.FromFile(task.RequestPath);
        var baseTitle = TaskTitleGenerator.FromText(seed, fallback);
        if (string.IsNullOrWhiteSpace(baseTitle)) baseTitle = "New task";
        var used = s.Query("SELECT json FROM tasks", row => RelayJson.Read<TaskRecord>(row.GetString(0)))
            .Where(other => other.TaskId != task.TaskId && SameRoute(other, task))
            .Select(VisibleTitle)
            .Where(title => title.Length > 0)
            .ToHashSet(StringComparer.OrdinalIgnoreCase);
        var candidate = baseTitle;
        for (var index = 2; used.Contains(candidate); index++)
            candidate = $"{baseTitle} ({index})";
        task.Title = candidate;
        return candidate;
    }

    private static string VisibleTitle(TaskRecord task) =>
        TaskTitleGenerator.Normalize(task.Title) is { Length: > 0 } title
            ? title
            : TaskTitleGenerator.FromFile(task.RequestPath, "");

    private static bool SameRoute(TaskRecord first, TaskRecord second) =>
        string.Equals(first.RequesterId, second.RequesterId, StringComparison.OrdinalIgnoreCase) &&
        string.Equals(first.RecipientId, second.RecipientId, StringComparison.OrdinalIgnoreCase);
}
