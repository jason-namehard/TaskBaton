using System.IO;

namespace TaskBaton.Desktop;

/// <summary>
/// Resolves helper executables in both layouts: the installer keeps them in the parent of gui\,
/// while the portable package keeps them beside the desktop executable.
/// </summary>
internal static class InstallLayout
{
    internal static string? FindFile(params string[] relativePaths)
    {
        foreach (var relative in relativePaths)
        {
            var candidate = Path.GetFullPath(Path.Combine(AppContext.BaseDirectory, relative));
            if (File.Exists(candidate)) return candidate;
        }
        return null;
    }
}
