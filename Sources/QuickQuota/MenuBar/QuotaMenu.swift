import AppKit

/// The menu of the gauge.
@MainActor
struct QuotaMenu {
    let store: QuotaStore
    let preferences: Preferences
    let tiles: Tiles
    let showCard: @MainActor () -> Void
    let settings: @MainActor () -> Void

    func make() -> NSMenu {
        let menu = NSMenu()
        menu.addItem(ActionItem("Refresh", key: "r", symbol: "arrow.clockwise", run: store.refreshAll))
        menu.addItem(.separator())
        for provider in preferences.shown {
            let summary = store.reading(of: provider).summary(now: store.now)
            menu.addItem(ActionItem("\(provider.name): \(summary)", symbol: provider.symbol, run: showCard))
        }
        menu.addItem(.separator())
        addEnd(to: menu)
        return menu
    }

    /// Without what the card has already.
    func makeShort() -> NSMenu {
        let menu = NSMenu()
        addEnd(to: menu)
        return menu
    }

    private func addEnd(to menu: NSMenu) {
        let show = ActionItem("Show floating tiles") { tiles.isShown.toggle() }
        show.state = tiles.isShown ? .on : .off
        menu.addItem(show)
        menu.addItem(.separator())
        NextUpMenu.closingItems(settings: settings).forEach(menu.addItem)
    }
}
