import SwiftUI

/// The settings window.
struct SettingsView: View {
    let app: QuotaApp

    var body: some View {
        Form {
            ProviderSettings(preferences: app.preferences, tools: app.tools, home: app.home)
            Section("Claude Code") { ClaudeConnectionView(link: app.claude) }
            OpenRouterSettings(key: app.openRouterKey)
            GeneralSettings(preferences: app.preferences, tiles: app.tiles, notifications: app.notifications)
            Section { NextUpFooter() }
        }
        .formStyle(.grouped)
        .frame(width: 520, height: 640)
        .onAppear(perform: look)
        .onChange(of: app.preferences.enabled) { app.store.refreshForViewing() }
        // The person may come back from System Settings, an editor or a terminal.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in look() }
    }

    private func look() {
        app.claude.look()
        app.openRouterKey.look()
        Task {
            await app.tools.look()
            if app.preferences.notifies { await app.notifications.checkPermission() }
        }
    }
}

/// A line, and what it means underneath.
struct ExplainedLabel: View {
    let title: String
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
            Text(text).font(.callout).foregroundStyle(Color.softText).fixedSize(horizontal: false, vertical: true)
        }
    }
}
