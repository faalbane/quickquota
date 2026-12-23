import SwiftUI

extension View {
    /// Dark glass, for the card and the tiles. It is dark in light mode too, so the view in the window needs a
    /// dark appearance as well.
    func onGlass(cornerRadius: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .circular)
        return background {
            Glass(cornerRadius: cornerRadius)
            shape.fill(Color(red: 0.09, green: 0.095, blue: 0.11).opacity(0.82))
        }
        .overlay {
            shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.22), .white.opacity(0.09)], startPoint: .top, endPoint: .bottom))
                .allowsHitTesting(false)
        }
    }
}

/// The blur of what is behind the window.
private struct Glass: NSViewRepresentable {
    let cornerRadius: CGFloat

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .hudWindow
        view.blendingMode = .behindWindow
        view.state = .active
        view.maskImage = corners
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {}

    /// The window server does the blurring, so it has to know the shape. Clipping the view is not enough.
    private var corners: NSImage {
        let side = cornerRadius * 2 + 1
        let image = NSImage(size: NSSize(width: side, height: side), flipped: false) { [cornerRadius] area in
            NSBezierPath(roundedRect: area, xRadius: cornerRadius, yRadius: cornerRadius).fill()
            return true
        }
        image.capInsets = NSEdgeInsets(top: cornerRadius, left: cornerRadius, bottom: cornerRadius, right: cornerRadius)
        image.resizingMode = .stretch
        return image
    }
}
