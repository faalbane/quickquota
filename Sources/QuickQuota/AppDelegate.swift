import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var app: QuotaApp?

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard !SingleInstance.handOver() else { return NSApp.terminate(nil) }
        let app = NextUp.isDemo ? Demo.makeApp() : makeApp()
        self.app = app
        app.start()
        #if DEBUG
        if Shots.folder != nil { return Demo.takeShots(of: app) }
        #endif
        if NextUp.isDemo { Demo.open(app) }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        app?.reopen()
        return false
    }

    private func makeApp() -> QuotaApp {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let preferences = Preferences(defaults: .standard)
        let finder = ToolFinder(
            usualFolders: { UsualPlaces.toolFolders(home: home) }, shell: UsualPlaces.loginShell, chosen: preferences.chosenTools
        )
        let program = Bundle.main.executableURL ?? URL(fileURLWithPath: CommandLine.arguments[0])
        let connection = ClaudeConnection(files: ClaudeFiles(home: home), app: program)
        try? connection.refreshScript()
        let keys = Keychain()
        return QuotaApp(home: home, preferences: preferences, finder: finder, connection: connection, keys: keys, sources: [
            .codex: Codex(tools: finder),
            .claude: ClaudeCode(tools: finder, connection: connection),
            .antigravity: Antigravity(tools: finder),
            .openrouter: OpenRouter(keys: keys),
        ])
    }
}
