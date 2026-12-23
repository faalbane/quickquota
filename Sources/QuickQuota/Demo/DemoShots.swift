#if DEBUG
import AppKit

extension Demo {
    /// Saves a picture of every window, in light and in dark, and quits.
    static func takeShots(of app: QuotaApp) {
        Task {
            do {
                try await takeAll(of: app)
            } catch {
                print("Could not take the pictures: \(error)")
            }
            NSApp.terminate(nil)
        }
    }

    private static func takeAll(of app: QuotaApp) async throws {
        let empty = makeApp(sources: DemoProblem.all)
        empty.store.refreshAll()
        // The numbers come in and the rings fill up.
        try await Task.sleep(for: .seconds(1))
        let anchor = NSScreen.main.map { CGRect(x: $0.frame.midX, y: $0.visibleFrame.maxY, width: 0, height: 0) } ?? .zero
        for dark in [false, true] {
            let look = dark ? "dark" : "light"
            for (card, name) in [(app.card, "card"), (empty.card, "card-empty")] {
                card.showQuietly(beside: anchor)
                try await Shots.save(card.panel, as: "\(name)-\(look)", dark: dark)
                card.close()
            }
            for (inColumn, name) in [(true, "tiles-column"), (false, "tiles")] {
                app.preferences.tilesInColumn = inColumn
                // Another shape takes another window.
                try await Task.sleep(for: .milliseconds(200))
                try await Shots.save(app.tiles.panel, as: "\(name)-\(look)", dark: dark)
            }
            try await save(app.settings, as: "settings-\(look)", dark: dark)
            // Nobody is connected the first time.
            app.claude.disconnect()
            try await save(app.welcome, as: "welcome-\(look)", dark: dark)
            app.claude.connect()
        }
    }

    private static func save(_ window: HostWindow, as name: String, dark: Bool) async throws {
        try await Shots.save(window.window, as: name, dark: dark)
        window.close()
    }
}

/// Every provider needs something else.
private struct DemoProblem: LimitSource {
    let problem: Problem

    func limits() async throws(Problem) -> Limits { throw problem }

    static let all: [Provider: any LimitSource] = [
        .codex: DemoProblem(problem: .signedOut),
        .claude: DemoProblem(problem: .notConnected),
        .antigravity: DemoProblem(problem: .notInstalled),
        .openrouter: DemoProblem(problem: .failed("OpenRouter could not be reached: The Internet connection appears to be offline.")),
    ]
}
#endif
