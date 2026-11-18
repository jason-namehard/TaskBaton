using System.IO;
using System.Linq;

namespace TaskBaton.Desktop;

/// <summary>
/// Resolves helper executables in both layouts: the installer keeps them in the parent of gui\,
/// while the portable package keeps them beside the desktop executable.
/// </summary>
internal static class InstallLayout
{
    internal static string? FindFile(params string[] relativePaths) =>
        FindFileForRoot(AppContext.BaseDirectory, relativePaths);

    internal static string? FindFileForRoot(string root, params string[] relativePaths)
    {
        foreach (var relative in relativePaths)
        {
            var candidate = Path.GetFullPath(Path.Combine(root, relative));
            if (!File.Exists(candidate)) continue;
            // Windows paths are case-insensitive, so TaskBaton.exe (the desktop host) would otherwise
            // satisfy a lookup for taskbaton.exe (the CLI). Require the exact file name.
            var directory = Path.GetDirectoryName(candidate)!;
            var name = Path.GetFileName(candidate);
            if (Directory.EnumerateFiles(directory).Any(file =>
                    string.Equals(Path.GetFileName(file), name, StringComparison.Ordinal)))
                return candidate;
        }
        return null;
    }
}
