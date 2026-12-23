import SwiftUI

/// What people see the first time.
struct Welcome: View {
    let tools: ToolShelf
    let claude: ClaudeLink
    let start: () -> Void

    var body: some View {
        WelcomeView(title: "See your AI coding limits\nbefore you hit them", points: points, button: "Show my limits", start: start) {
            ClaudeOffer(tools: tools, link: claude)
        }
        .task { await tools.look() }
    }

    private var points: [WelcomeView<ClaudeOffer>.Point] {
        [
            found,
            .init(
                symbol: "gauge.with.dots.needle.67percent", title: "Reads only your limits",
                text: "It asks each tool how much is left and when that resets. It never sees your logins, your prompts or your code."
            ),
            .init(
                symbol: "lock", title: "Nothing is sent to us",
                text: "The tools look up your limits themselves. QuickQuota goes online only if you add an OpenRouter key, to ask about that key."
            ),
        ]
    }

    private var found: WelcomeView<ClaudeOffer>.Point {
        let symbol = "magnifyingglass"
        guard let found = tools.found else {
            return .init(symbol: symbol, title: "Looking for your tools…", text: "Codex, Claude Code and Antigravity.")
        }
        let names = Provider.allCases.filter { $0.tool.flatMap { found[$0] } != nil }.map(\.name)
        guard !names.isEmpty else {
            return .init(symbol: symbol, title: "No tools found yet", text: "Install Codex, Claude Code or Antigravity, or add an OpenRouter key in Settings.")
        }
        let list = names.formatted(.list(type: .and).locale(Locale(identifier: "en_GB")))
        var text = "What is left appears in the menu bar and in small tiles that stay on top of your windows. You can add an OpenRouter key in Settings."
        if found[.claude] != nil, claude.state != .connected { text += " Claude Code needs one more step, below." }
        return .init(symbol: symbol, title: "Found \(list)", text: text)
    }
}

/// Claude Code needs one more step, which is up to the person.
private struct ClaudeOffer: View {
    let tools: ToolShelf
    let link: ClaudeLink

    var body: some View {
        if tools.found?[.claude] != nil {
            ClaudeConnectionView(link: link)
                .padding(12)
                .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
    }
}
