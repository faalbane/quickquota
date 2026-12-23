import SwiftUI

/// A ring that is as full as the limit is, with the percentage in the middle. Grey when the number is old.
struct Ring: View {
    let percentLeft: Double
    let isStale: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static let size: CGFloat = 44
    private static let line: CGFloat = 3.5

    var body: some View {
        ZStack {
            Circle().stroke(.white.opacity(0.13), lineWidth: Self.line)
            Circle()
                .trim(from: 0, to: percentLeft / 100)
                .stroke(isStale ? .white.opacity(0.55) : Level(percentLeft: percentLeft).color, style: StrokeStyle(lineWidth: Self.line, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text(Wording.percent(percentLeft))
                .font(.system(size: 11.5, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(.white.opacity(isStale ? 0.7 : 1))
        }
        .padding(Self.line / 2)
        .frame(width: Self.size, height: Self.size)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.4), value: percentLeft)
    }
}
