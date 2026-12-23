/// The services whose limits can be shown.
enum Provider: String, CaseIterable, Identifiable, Sendable {
    case codex, claude, antigravity, openrouter

    var id: Self { self }

    var name: String {
        switch self {
        case .codex: "Codex"
        case .claude: "Claude Code"
        case .antigravity: "Antigravity"
        case .openrouter: "OpenRouter"
        }
    }

    /// For notifications and the small tiles.
    var shortName: String { self == .claude ? "Claude" : name }

    /// A plain symbol, not an imitation of anyone's logo.
    var symbol: String {
        switch self {
        case .codex: "curlybraces"
        case .claude: "text.bubble"
        case .antigravity: "paperplane"
        case .openrouter: "network"
        }
    }

    /// The command line tool that knows the limits. OpenRouter is asked over the internet instead.
    var tool: Tool? {
        switch self {
        case .codex: .codex
        case .claude: .claude
        case .antigravity: .agy
        case .openrouter: nil
        }
    }
}
