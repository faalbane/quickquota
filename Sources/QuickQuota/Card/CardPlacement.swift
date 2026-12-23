import Foundation

/// Where the card goes. Only arithmetic, so it can be tested without a screen.
enum CardPlacement {
    static let gap: CGFloat = 8

    /// Under the thing that was clicked, or above it in the lower half of the screen. When there is no room for
    /// that, next to it, on the side that has more.
    static func frame(of size: CGSize, beside anchor: CGRect, in screen: CGRect) -> CGRect {
        let area = screen.insetBy(dx: gap, dy: gap)
        let isLow = anchor.midY < screen.midY
        let y = isLow ? anchor.maxY + gap : anchor.minY - gap - size.height
        let above = PanelPlacement.clamp(CGRect(x: anchor.midX - size.width / 2, y: y, width: size.width, height: size.height), into: area)
        guard above.intersects(anchor) else { return above }
        let x = anchor.midX > screen.midX ? anchor.minX - gap - size.width : anchor.maxX + gap
        let beside = CGRect(x: x, y: isLow ? anchor.minY : anchor.maxY - size.height, width: size.width, height: size.height)
        return PanelPlacement.clamp(beside, into: area)
    }
}
