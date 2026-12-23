import Foundation

/// What `QuickQuota --save-claude-limits` does. The status line script runs it with Claude Code's status as input.
enum StatusLineCommand {
    static let flag = "--save-claude-limits"

    static func run() -> Never {
        // Claude Code waits for its status line, so give up rather than hang.
        alarm(5)
        let status = FileHandle.standardInput.readDataToEndOfFile()
        let file = ClaudeFiles(home: FileManager.default.homeDirectoryForCurrentUser).limits
        if let line = save(status, in: file, now: Date()) { print(line) }
        exit(0)
    }

    /// Keeps the limits from the status, and returns them in short.
    static func save(_ status: Data, in file: URL, now: Date) -> String? {
        guard let status = ClaudeStatus(status) else { return nil }
        let known = ClaudeLimits(in: file)
        let limits = status.limits(after: known, now: now)
        guard !limits.windows.isEmpty else { return nil }
        if limits != known { try? limits.write(to: file) }
        return limits.statusLine(at: now)
    }
}
