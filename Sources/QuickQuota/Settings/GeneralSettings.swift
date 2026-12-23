import SwiftUI

/// When to ask, what to show, and what to say.
struct GeneralSettings: View {
    @Bindable var preferences: Preferences
    @Bindable var tiles: Tiles
    let notifications: Notifications

    var body: some View {
        Section("General") {
            Picker("Refresh every", selection: $preferences.refreshMinutes) {
                ForEach(Preferences.refreshChoices, id: \.self) { Text("\($0) minutes") }
            }
            Toggle("Show the lowest percentage in the menu bar", isOn: $preferences.showsPercentInMenuBar)
            VStack(alignment: .leading, spacing: 4) {
                Toggle("Notify me when a limit is low, and when it is full again", isOn: $preferences.notifies)
                if preferences.notifies && notifications.isRefused {
                    HStack(spacing: 6) {
                        Text("macOS does not let QuickQuota show notifications.")
                        Button("Open Notification Settings", action: notifications.openSystemSettings).buttonStyle(.link)
                    }
                    .font(.caption)
                    .foregroundStyle(Color.softText)
                }
            }
            .onChange(of: preferences.notifies) {
                if preferences.notifies { Task { await notifications.askForPermission() } }
            }
            LaunchAtLoginToggle()
        }
        Section("Floating tiles") {
            Toggle("Show floating tiles", isOn: $tiles.isShown)
            if tiles.isShown {
                Picker("Arrange them in", selection: $preferences.tilesInColumn) {
                    Text("A row").tag(false)
                    Text("A column").tag(true)
                }
                Toggle("Show them over full-screen apps", isOn: $preferences.tilesOverFullScreenApps)
                HStack {
                    Text("Drag them anywhere you like.").foregroundStyle(Color.softText)
                    Spacer()
                    Button("Move back to the corner", action: tiles.moveBackToCorner)
                }
            }
        }
    }
}
