import Foundation

/// Made-up limits, for pictures and for trying things out. No tool is started, the home folder is a temporary
/// one, and the settings live in memory.
@MainActor
enum Demo {
    static func makeApp(sources: [Provider: any LimitSource] = DemoSource.all) -> QuotaApp {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent("QuickQuota demo", isDirectory: true)
        try? fill(home)
        let connection = ClaudeConnection(files: ClaudeFiles(home: home), app: URL(fileURLWithPath: "/usr/bin/true"))
        try? connection.connect()

        let preferences = Preferences(defaults: MemoryDefaults())
        preferences.enabled = Set(Provider.allCases)
        preferences.wasWelcomed = true
        let tools = home.appendingPathComponent(".local/bin")
        return QuotaApp(
            home: home, preferences: preferences, finder: ToolFinder(usualFolders: { [tools] }, shell: nil),
            connection: connection, keys: MemoryKeys("demo"), sources: sources
        )
    }

    /// Opens the card without taking the keyboard from whatever the person is doing.
    static func open(_ app: QuotaApp) {
        Task {
            try? await Task.sleep(for: .seconds(1))
            app.card.showQuietly(beside: app.tiles.panel.frame)
        }
    }

    /// Tools that do nothing, and settings for Claude Code to connect to.
    private static func fill(_ home: URL) throws {
        let files = FileManager.default
        try? files.removeItem(at: home)
        let (tools, claude) = (home.appendingPathComponent(".local/bin"), home.appendingPathComponent(".claude"))
        for folder in [tools, claude] { try files.createDirectory(at: folder, withIntermediateDirectories: true) }
        for tool in Tool.allCases {
            files.createFile(atPath: tools.appendingPathComponent(tool.rawValue).path, contents: Data("#!/bin/sh\n".utf8), attributes: [.posixPermissions: 0o755])
        }
        try Data("{}\n".utf8).write(to: claude.appendingPathComponent("settings.json"))
    }
}
