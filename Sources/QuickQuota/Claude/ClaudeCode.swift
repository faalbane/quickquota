import Foundation

/// Claude Code tells its limits to nobody but its status line. This reads what the connection has kept from
/// there, and asks `claude auth status` who is signed in.
actor ClaudeCode: LimitSource {
    /// Starting Claude Code takes a second of work, and people rarely sign out.
    private static let accountIsGoodFor: TimeInterval = 60 * 60

    private let tools: ToolFinder
    private let connection: ClaudeConnection
    private let now: @Sendable () -> Date
    private var account: ClaudeAccount?
    private var accountAsked = Date.distantPast

    init(tools: ToolFinder, connection: ClaudeConnection, now: @escaping @Sendable () -> Date = { Date() }) {
        self.tools = tools
        self.connection = connection
        self.now = now
    }

    func limits() async throws(Problem) -> Limits {
        let tool = await tools.find(.claude)
        switch connection.state {
        case .connected: break
        case .notConnected, .undone: throw tool == nil ? .notInstalled : .notConnected
        case .unreadable(let reason): throw .failed(reason)
        }
        if let tool { await askWhoIsSignedIn(tool) }
        if account?.isSignedIn == false {
            // The next person to sign in may have another account.
            try? FileManager.default.removeItem(at: connection.files.limits)
            throw .signedOut
        }
        // Read after that, because new limits may have come in while Claude Code was starting.
        let known = ClaudeLimits(in: connection.files.limits)
        if tool == nil && known == nil { throw .notInstalled }
        if account?.hasSubscription == false { throw .failed("Claude Code is not using a subscription, so it has no limits to show.") }
        guard let known else { throw .waiting("Connected. The numbers come with Claude Code's next answer.") }
        return Limits(windows: known.windows, plan: account?.plan, time: known.time)
    }

    private func askWhoIsSignedIn(_ tool: InstalledTool) async {
        let isKnown = account?.isSignedIn == true && now().timeIntervalSince(accountAsked) < Self.accountIsGoodFor
        guard !isKnown else { return }
        accountAsked = now()
        // Without an answer the limits still count: they say themselves how old they are.
        account = (try? await tool.answer("Claude Code", ["auth", "status"], within: 15)).flatMap(ClaudeAccount.init)
    }
}

/// What `claude auth status` says.
struct ClaudeAccount: Equatable {
    let isSignedIn: Bool
    let hasSubscription: Bool
    let plan: String?

    /// Nil when Claude Code failed instead of answering, which says nothing about the account.
    init?(_ answer: ToolAnswer) {
        struct Status: Decodable {
            let loggedIn: Bool
            let authMethod: String?
            let subscriptionType: String?
        }
        guard let status = try? JSONDecoder().decode(Status.self, from: answer.output) else { return nil }
        isSignedIn = status.loggedIn
        hasSubscription = !["api_key", "api_key_helper", "third_party"].contains(status.authMethod)
        plan = status.subscriptionType?.replacing("_", with: " ").capitalized
    }
}
