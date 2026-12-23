import AppKit

/// The gauge in the menu bar. A click opens the card, a right click the menu.
@MainActor
final class StatusItem: NSObject {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let store: QuotaStore
    private let preferences: Preferences
    private let click: @MainActor () -> Void
    private let menu: @MainActor () -> NSMenu

    init(store: QuotaStore, preferences: Preferences, click: @escaping @MainActor () -> Void, menu: @escaping @MainActor () -> NSMenu) {
        self.store = store
        self.preferences = preferences
        self.click = click
        self.menu = menu
        super.init()
        item.button?.target = self
        item.button?.action = #selector(clicked)
        item.button?.sendAction(on: [.leftMouseDown, .rightMouseDown])
        item.button?.imagePosition = .imageLeading
        follow { [weak self] in self?.draw() }
    }

    /// Where it is on the screen, or nil when there is no room for it in the menu bar.
    var frame: CGRect? {
        guard let button = item.button, let window = button.window else { return nil }
        let frame = window.convertToScreen(button.convert(button.bounds, to: nil))
        return NSScreen.screens.contains { $0.frame.contains(frame) } ? frame : nil
    }

    private func draw() {
        let lowest = store.lowest
        let symbol = NSImage(systemSymbolName: Gauge.symbol(percentLeft: lowest?.percentLeft), accessibilityDescription: nil)
        item.button?.image = symbol?.withSymbolConfiguration(.init(pointSize: 14, weight: .medium))
        let text = preferences.showsPercentInMenuBar ? lowest.map { Wording.percent($0.percentLeft) } : nil
        item.button?.attributedTitle = NSAttributedString(string: text.map { " \($0)" } ?? "", attributes: [
            .font: NSFont.monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular),
            .foregroundColor: lowest?.isStale == true ? NSColor.oldNumber : NSColor.labelColor,
        ])
        let summaries = preferences.shown.map { "\($0.name): \(store.reading(of: $0).summary(now: store.now))" }
        item.button?.toolTip = summaries.joined(separator: "\n")
        item.button?.setAccessibilityLabel("QuickQuota")
        item.button?.setAccessibilityValue(lowest.map {
            "\(Wording.percent($0.percentLeft)) left at the lowest\($0.isStale ? ", not up to date" : "")"
        })
    }

    @objc private func clicked() {
        let event = NSApp.currentEvent
        guard event?.type == .rightMouseDown || event?.modifierFlags.contains(.control) == true else { return click() }
        // A menu that is always set would open on every click.
        item.menu = menu()
        item.button?.performClick(nil)
        item.menu = nil
    }
}

private extension NSColor {
    /// Fainter than `labelColor`, but not as faint as `secondaryLabelColor`, which is hard to read in the menu bar.
    static let oldNumber = NSColor(name: nil) { appearance in
        NSColor(white: appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? 1 : 0, alpha: 0.68)
    }
}

enum Gauge {
    /// The needle points to what is left.
    static func symbol(percentLeft: Double?) -> String {
        let steps = [0, 33, 50, 67, 100]
        let nearest = steps.min { abs(Double($0) - (percentLeft ?? 50)) < abs(Double($1) - (percentLeft ?? 50)) }
        return "gauge.with.dots.needle.\(nearest ?? 50)percent"
    }
}
