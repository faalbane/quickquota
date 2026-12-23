import Foundation

/// The files that the connection to Claude Code is made of.
struct ClaudeFiles: Sendable {
    /// Claude Code's own settings.
    let settings: URL
    /// What Claude Code hands its status to while it is connected.
    let script: URL
    /// The limits that Claude Code reported last.
    let limits: URL

    init(home: URL) {
        let support = home.appendingPathComponent("Library/Application Support/QuickQuota")
        settings = home.appendingPathComponent(".claude/settings.json")
        script = support.appendingPathComponent("claude-status-line.sh")
        limits = support.appendingPathComponent("claude-limits.json")
    }
}
