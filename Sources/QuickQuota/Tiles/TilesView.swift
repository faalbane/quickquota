import SwiftUI

/// One ring per provider, in a row or a column. It shows the limit that runs out first.
struct TilesView: View {
    let store: QuotaStore
    let preferences: Preferences
    let panel: FloatingPanel
    let openCard: () -> Void
    let hide: () -> Void

    static let tile = CGSize(width: 66, height: 68)
    private static let padding: CGFloat = 6

    static func size(count: Int, inColumn: Bool) -> CGSize {
        let (across, down) = inColumn ? (1, count) : (count, 1)
        return CGSize(width: CGFloat(across) * tile.width + 2 * padding, height: CGFloat(down) * tile.height + 2 * padding)
    }

    var body: some View {
        let layout = preferences.tilesInColumn ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))
        layout {
            ForEach(preferences.shown) { provider in
                Tile(provider: provider, reading: store.reading(of: provider), now: store.now)
                    .dragsPanel(panel, onClick: openCard)
            }
        }
        .padding(Self.padding)
        .onGlass(cornerRadius: 18)
        .contextMenu {
            Button("Refresh", action: store.refreshAll)
            Button("Hide floating tiles", action: hide)
        }
    }
}

private struct Tile: View {
    let provider: Provider
    let reading: Reading
    let now: Date

    var body: some View {
        VStack(spacing: 4) {
            if let window = reading.limits?.tightest {
                Ring(percentLeft: window.percentLeft, isStale: reading.isStale)
            } else {
                Image(systemName: symbol)
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(.white.opacity(0.7))
                    .frame(width: Ring.size, height: Ring.size)
                    .background(Circle().stroke(.white.opacity(0.13), lineWidth: 3.5).padding(1.75))
            }
            Text(provider.shortName)
                .font(.system(size: 9.5, weight: .medium))
                .foregroundStyle(.white.opacity(0.8))
        }
        .frame(width: TilesView.tile.width, height: TilesView.tile.height)
        .help("\(provider.name): \(reading.summary(now: now))")
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(provider.name)
        .accessibilityValue(reading.summary(now: now))
        .accessibilityHint("Shows all limits")
    }

    private var symbol: String {
        switch reading {
        case .missing(.waiting): "ellipsis"
        case .missing: "exclamationmark"
        // Connected and well, but with nothing that can run out.
        case .live, .stale: provider.symbol
        }
    }
}
