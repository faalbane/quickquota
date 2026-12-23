import AppKit
import Observation

/// The floating strip of tiles. Its window has a fixed size, so another number of tiles takes another window,
/// which finds its place by the same name.
@MainActor @Observable
final class Tiles {
    /// Whether the person wants to see them.
    var isShown: Bool { didSet { panel.isShown = isShown } }

    @ObservationIgnored private(set) var panel: FloatingPanel
    private let store: QuotaStore
    private let preferences: Preferences
    private let openCard: (CGRect) -> Void

    init(store: QuotaStore, preferences: Preferences, openCard: @escaping (_ beside: CGRect) -> Void) {
        self.store = store
        self.preferences = preferences
        self.openCard = openCard
        let panel = Self.makePanel(for: preferences)
        self.panel = panel
        isShown = panel.isShown
    }

    /// Shows the tiles, and keeps up with the settings from here on.
    func start() {
        fill()
        follow { [weak self] in self?.update() }
    }

    func moveBackToCorner() { panel.resetPosition() }

    private func update() {
        if panel.frame.size != Self.size(for: preferences) {
            panel.orderOut(nil)
            // The tiles hold on to their window, and it to them.
            panel.contentView = nil
            panel = Self.makePanel(for: preferences)
            fill()
        }
        panel.showsOverFullScreenApps = preferences.tilesOverFullScreenApps
        if preferences.shown.isEmpty || !isShown { panel.orderOut(nil) } else { panel.orderFrontRegardless() }
    }

    private func fill() {
        panel.setContent(TilesView(
            store: store, preferences: preferences, panel: panel,
            openCard: { [weak self] in self.map { $0.openCard($0.panel.frame) } },
            hide: { [weak self] in self?.isShown = false }
        ))
        // Dark in light mode too, like the card.
        panel.contentView?.appearance = NSAppearance(named: .darkAqua)
        panel.invalidateShadow()
    }

    private static func size(for preferences: Preferences) -> CGSize {
        TilesView.size(count: preferences.shown.count, inColumn: preferences.tilesInColumn)
    }

    private static func makePanel(for preferences: Preferences) -> FloatingPanel {
        let panel = FloatingPanel(name: "tiles", size: size(for: preferences), corner: .bottomRight, defaults: preferences.defaults)
        panel.hasShadow = true
        return panel
    }
}
