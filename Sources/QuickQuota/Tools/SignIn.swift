import AppKit

/// Signing in happens in Terminal, with the tool's own command. A `.command` file opens there without
/// permission to control Terminal, and QuickQuota never gets to see what the person types.
enum SignIn {
    @MainActor
    static func open(_ tool: Tool, _ installed: InstalledTool) throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("Sign in with \(tool.rawValue).command")
        try Data(script(tool, installed).utf8).write(to: file, options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: file.path)
        NSWorkspace.shared.open(file)
    }

    static func script(_ tool: Tool, _ installed: InstalledTool) -> String {
        """
        #!/bin/sh
        # Written by QuickQuota to sign in to \(tool.rawValue). It deletes itself.
        rm -f "$0"
        export PATH=\(ClaudeScript.quoted(installed.environment["PATH"] ?? ""))
        exec \(ClaudeScript.quoted(installed.url.path)) \(tool.signIn.joined(separator: " "))

        """
    }
}
