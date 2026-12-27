using System.Diagnostics;
using System.IO;
using System.Windows;
using TaskBaton.Core;
using TaskBaton.Desktop;

namespace TaskBaton.Desktop.Smoke;

internal static partial class Program
{
    // Opt-in endurance check. Only the real window's watcher may import receipts.
    private static int RunTrayWatch(string directory, TimeSpan duration)
    {
        if (duration <= TimeSpan.Zero) throw new ArgumentOutOfRangeException(nameof(duration));
        var root = Path.GetFullPath(directory);
        if (Directory.Exists(root)) throw new IOException("Fixture directory must be new.");
        var service = new RelayService(Path.Combine(root, "station"));
        service.Initialize();
        service.RegisterManual("writer", "fixture", "Writer");
        service.RegisterManual("reviewer", "fixture", "Reviewer");
        Appearance.Save(service.Home, new DesktopPreferences("en", CloseToTray: true, NotificationSound: "none"));
        var app = new Application();
        var window = new MainWindow(service) { ShowActivated = false, ShowInTaskbar = false, WindowState = WindowState.Minimized };
        var clock = new Stopwatch();
        var rounds = 0;
        void Report(string status, string? error = null)
        {
            var result = new { status, rounds, elapsed = clock.Elapsed, at = DateTimeOffset.UtcNow, error };
            File.WriteAllText(Path.Combine(root, "report.json"), RelayJson.Write(result));
        }
        window.Loaded += async (_, _) =>
        {
            try
            {
                await window.Dispatcher.InvokeAsync(() => window.RequestClose());
                if (window.IsVisible || service.DesktopExecutable() is not null)
                    throw new InvalidOperationException("Expected a hidden window and no external notification helper.");
                clock.Start();
                while (true)
                {
                    var source = Path.Combine(root, $"review-{rounds}.md");
                    File.WriteAllText(source, $"Review pass {rounds}");
                    var task = service.CreateFileHandoff(new("writer", "reviewer", source)).Task;
                    var path = service.ManualReceiptPath(task);
                    var latency = Stopwatch.StartNew();
                    foreach (var (status, target) in new[] { ("working", TaskState.Running), ("done", TaskState.Succeeded) })
                    {
                        var receipt = new ManualReceipt(task.TaskId, task.AttemptId, "reviewer", 0, status, false, TaskComplete: status == "done");
                        File.WriteAllText(path + ".tmp", RelayJson.Write(receipt));
                        File.Move(path + ".tmp", path, overwrite: true);
                        await Wait(() => service.Status(task.TaskId).Task.State == target, attempts: 400);
                    }
                    if (window.IsVisible || service.Audit(task.TaskId).Count(e => e.Event == "manual.done") != 1)
                        throw new InvalidOperationException("Expected one completion while hidden.");
                    var sample = new { at = DateTimeOffset.UtcNow, elapsed = clock.Elapsed, round = ++rounds,
                        receiptMilliseconds = latency.ElapsedMilliseconds, workingSetBytes = Environment.WorkingSet };
                    File.AppendAllText(Path.Combine(root, "samples.jsonl"), System.Text.Json.JsonSerializer.Serialize(sample) + "\n");
                    if (clock.Elapsed >= duration) break;
                    Report("running");
                    var remaining = duration - clock.Elapsed;
                    if (remaining > TimeSpan.Zero)
                        await Task.Delay(remaining < TimeSpan.FromMinutes(30) ? remaining : TimeSpan.FromMinutes(30));
                }
                Report("passed");
                app.Shutdown(0);
            }
            catch (Exception error)
            {
                Report("failed", error.ToString());
                app.Shutdown(1);
            }
        };
        return app.Run(window);
    }
}
