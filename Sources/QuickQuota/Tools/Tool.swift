import Foundation

/// The command line tools QuickQuota may start.
enum Tool: String, CaseIterable, Sendable {
    case codex, claude, agy

    var installPage: URL {
        switch self {
        case .codex: URL(string: "https://learn.chatgpt.com/docs/codex/cli")!
        case .claude: URL(string: "https://code.claude.com/docs/en/setup")!
        case .agy: URL(string: "https://antigravity.google/docs/cli/install")!
        }
    }

    /// The tool's own command for signing in.
    var signIn: [String] {
        switch self {
        case .codex, .agy: ["login"]
        case .claude: ["auth", "login"]
        }
    }
}
