namespace TaskBaton.Desktop;

internal static class RelayMarkdown
{
    // Only unwrap the outer header written by ManagedWorkspace.Publish.
    // User front matter inside the request belongs to the request.
    public static int BodyStart(string text)
    {
        var separator = text.StartsWith("---\nrelay_version: 1\n", StringComparison.Ordinal) ? "\n---\n\n"
            : text.StartsWith("---\r\nrelay_version: 1\r\n", StringComparison.Ordinal) ? "\r\n---\r\n\r\n"
            : null;
        if (separator is null) return 0;
        var end = text.IndexOf(separator, StringComparison.Ordinal);
        return end < 0 ? 0 : end + separator.Length;
    }
}
