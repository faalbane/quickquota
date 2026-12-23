import SwiftUI

/// Every provider with its limits. The size follows the content, up to the height there is on the screen.
struct CardView: View {
    let store: QuotaStore
    let preferences: Preferences
    let actions: CardActions
    let maxHeight: CGFloat

    static let cornerRadius: CGFloat = 16

    var body: some View {
        ViewThatFits(in: .vertical) {
            content
            ScrollView { content }
        }
        .frame(width: 380)
        .frame(maxHeight: maxHeight)
        .onGlass(cornerRadius: Self.cornerRadius)
    }

    private var content: some View {
        VStack(spacing: 8) {
            CardHeader(isRefreshing: !store.refreshing.isEmpty, actions: actions)
            ForEach(preferences.shown) { provider in
                ProviderSection(provider: provider, reading: store.reading(of: provider), now: store.now, actions: actions)
            }
            if preferences.shown.isEmpty {
                HStack {
                    Text("No provider is turned on.").foregroundStyle(.white.opacity(0.7))
                    Spacer()
                    Button("Settings…", action: actions.openSettings)
                }
                .onPlate()
            }
        }
        .padding(10)
    }
}

private struct CardHeader: View {
    let isRefreshing: Bool
    let actions: CardActions

    var body: some View {
        HStack(spacing: 14) {
            Text("Your limits").font(.headline)
            Spacer()
            Button(action: actions.refresh) { Image(systemName: "arrow.clockwise") }
                .opacity(isRefreshing ? 0 : 1)
                .overlay { if isRefreshing { ProgressView().controlSize(.small) } }
                .disabled(isRefreshing)
                .help("Refresh")
                .accessibilityLabel(isRefreshing ? "Refreshing" : "Refresh")
            Button(action: actions.showMenu) { Image(systemName: "ellipsis.circle") }
                .help("More")
                .accessibilityLabel("More")
        }
        .buttonStyle(.plain)
        .imageScale(.large)
        .foregroundStyle(.white.opacity(0.9))
        .padding(.horizontal, 6)
        .frame(height: 26)
    }
}

extension View {
    /// The lighter plate that one provider stands on.
    func onPlate() -> some View {
        padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.white.opacity(0.055), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
    }
}
