import AppKit
import SwiftUI

/// The card and its window. It takes the keyboard without taking the focus away from the app behind it, and
/// goes away with a click somewhere else, Escape or Command-W.
@MainActor
final class Card: NSObject, NSWindowDelegate {
    let panel = CardPanel()
    private let willShow: @MainActor () -> Void
    private let content: (_ maxHeight: CGFloat) -> CardView
    private var anchor = CGRect.zero
    private var closed = Date.distantPast

    init(willShow: @escaping @MainActor () -> Void, content: @escaping (_ maxHeight: CGFloat) -> CardView) {
        self.willShow = willShow
        self.content = content
        super.init()
        panel.delegate = self
    }

    /// - Parameter anchor: what was clicked, in screen coordinates.
    func toggle(beside anchor: CGRect) {
        // The click that asks for this has already closed an open card by taking the keyboard from it.
        let wasJustClosed = Date().timeIntervalSince(closed) < 0.3
        if panel.isVisible { panel.orderOut(nil) } else if !wasJustClosed { show(beside: anchor) }
    }

    func show(beside anchor: CGRect) {
        showQuietly(beside: anchor)
        panel.makeKey()
    }

    /// Shows the card, but leaves the keyboard where it is.
    func showQuietly(beside anchor: CGRect) {
        willShow()
        self.anchor = anchor
        let hosting = NSHostingController(rootView: content(screen.height - 2 * CardPlacement.gap))
        hosting.sizingOptions = .preferredContentSize
        // The card is dark in light mode too, and so are its buttons.
        hosting.view.appearance = NSAppearance(named: .darkAqua)
        panel.contentViewController = hosting
        panel.setContentSize(hosting.view.fittingSize)
        place()
        panel.orderFrontRegardless()
    }

    func close() { panel.orderOut(nil) }

    func windowDidResignKey(_ notification: Notification) {
        closed = Date()
        panel.orderOut(nil)
    }

    /// The content has become taller or smaller.
    func windowDidResize(_ notification: Notification) { place() }

    private func place() {
        panel.setFrame(CardPlacement.frame(of: panel.frame.size, beside: anchor, in: screen), display: true)
        panel.invalidateShadow()
    }

    private var screen: CGRect {
        let screens = NSScreen.screens
        let screen = screens.first { $0.frame.intersects(anchor) } ?? NSScreen.main ?? screens.first
        return screen?.visibleFrame ?? .zero
    }
}

final class CardPanel: NSPanel {
    init() {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        backgroundColor = .clear
        isOpaque = false
        hasShadow = true
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        allowsToolTipsWhenApplicationIsInactive = true
        animationBehavior = .utilityWindow
        title = "Your limits"
    }

    override var canBecomeKey: Bool { true }

    /// Every way to close the card ends here. It lets go of its views, which would go on updating unseen.
    override func orderOut(_ sender: Any?) {
        super.orderOut(sender)
        Task {
            // It takes a moment to fade out, and somebody may open it again.
            try? await Task.sleep(for: .seconds(1))
            if !isVisible {
                contentViewController = nil
                contentView = nil
            }
        }
    }

    override func cancelOperation(_ sender: Any?) { orderOut(sender) }

    override func performClose(_ sender: Any?) { orderOut(sender) }

    /// A window without a close button would turn "Close" in the menu off, and Command-W with it.
    override func validateMenuItem(_ item: NSMenuItem) -> Bool {
        item.action == #selector(performClose) || super.validateMenuItem(item)
    }
}
