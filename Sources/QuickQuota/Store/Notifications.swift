import AppKit
import Observation
import UserNotifications

/// Shows alerts in Notification Center, once the person has turned them on and macOS allows them.
@MainActor @Observable
final class Notifications: NSObject, UNUserNotificationCenterDelegate {
    /// The person said no to macOS, now or earlier.
    private(set) var isRefused = false
    @ObservationIgnored var onClick: @MainActor () -> Void = {}

    /// Nil in the demo, and without an app bundle, which macOS insists on.
    private let center: UNUserNotificationCenter?

    override init() {
        center = NextUp.isDemo || Bundle.main.bundleIdentifier == nil ? nil : .current()
        super.init()
        center?.delegate = self
    }

    /// Asks macOS for permission. It only shows its question the first time.
    func askForPermission() async {
        let isAllowed = try? await center?.requestAuthorization(options: [.alert, .sound])
        isRefused = isAllowed == false
    }

    /// Looks again whether macOS allows notifications. The person may have been to System Settings.
    func checkPermission() async {
        isRefused = await center?.notificationSettings().authorizationStatus == .denied
    }

    func show(_ alert: LimitAlert) {
        let content = UNMutableNotificationContent()
        content.title = alert.title
        content.body = alert.text
        content.sound = .default
        center?.add(UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil))
    }

    func openSystemSettings() {
        let id = Bundle.main.bundleIdentifier ?? ""
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension?id=\(id)")!)
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        await onClick()
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions { [.banner, .sound] }
}
