import Foundation
import Testing
@testable import QuickQuota

@MainActor
struct PreferencesTests {
    private let defaults = MemoryDefaults()

    @Test func startsWithSensibleChoices() {
        let preferences = Preferences(defaults: defaults)
        #expect(preferences.order == Provider.allCases)
        #expect(preferences.shown.isEmpty)
        #expect(preferences.refreshMinutes == 10)
        #expect(preferences.showsPercentInMenuBar)
        #expect(preferences.tilesOverFullScreenApps)
        #expect(!preferences.notifies)
        #expect(!preferences.wasWelcomed)
    }

    @Test func remembersEverything() {
        let first = Preferences(defaults: defaults)
        first.enabled = [.claude, .openrouter]
        first.move(.openrouter, by: -1)
        first.move(.codex, by: -1)
        first.refreshMinutes = 30
        first.showsPercentInMenuBar = false
        first.tilesInColumn = true
        first.tilesOverFullScreenApps = false
        first.notifies = true
        first.chosenTools[.codex] = URL(fileURLWithPath: "/tools/codex")
        first.wasWelcomed = true

        let second = Preferences(defaults: defaults)
        #expect(second.order == [.codex, .claude, .openrouter, .antigravity])
        #expect(second.shown == [.claude, .openrouter])
        #expect(second.refreshMinutes == 30)
        #expect(!second.showsPercentInMenuBar)
        #expect(second.tilesInColumn)
        #expect(!second.tilesOverFullScreenApps)
        #expect(second.notifies)
        #expect(second.chosenTools == [.codex: URL(fileURLWithPath: "/tools/codex")])
        #expect(second.wasWelcomed)
        second.chosenTools[.codex] = nil
        #expect(Preferences(defaults: defaults).chosenTools.isEmpty)
    }

    @Test func namesNobodyKnowsAreLeftOut() {
        defaults.set(["gemini", "openrouter", "codex"], forKey: "providers.order")
        defaults.set(["copilot", "codex"], forKey: "providers.enabled")
        defaults.set(7, forKey: "refresh.minutes")
        let preferences = Preferences(defaults: defaults)
        #expect(preferences.order == [.openrouter, .codex, .claude, .antigravity])
        #expect(preferences.shown == [.codex])
        #expect(preferences.refreshMinutes == 10)
    }

    @Test func takesTheProvidersOfTheOldVersionAndLeavesItsFileAlone() throws {
        let scratch = try Scratch()
        #expect(OldVersion.enabledProviders(home: scratch.home).isEmpty)
        let state = #"{"enabledProviders":["gemini","claude","openrouter","copilot"],"selected":"claude"}"#
        try scratch.put(state, at: "Library/Application Support/QuickQuota/state.json")
        #expect(OldVersion.enabledProviders(home: scratch.home) == [.claude, .openrouter])
        #expect(try scratch.text("Library/Application Support/QuickQuota/state.json") == state)
        try scratch.put("{", at: "Library/Application Support/QuickQuota/state.json")
        #expect(OldVersion.enabledProviders(home: scratch.home).isEmpty)
    }
}
