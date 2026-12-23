import SwiftUI

/// Explains the connection to Claude Code before it is made, and undoes it.
struct ClaudeConnectionView: View {
    let link: ClaudeLink

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                ExplainedLabel(title: title, text: explanation)
                Spacer(minLength: 0)
                button
            }
            if let problem = link.problem { ProblemText(problem) }
        }
    }

    private var title: String {
        switch link.state {
        case .connected: "Connected to Claude Code"
        case .notConnected: "Connect Claude Code"
        case .undone: "The connection to Claude Code was undone"
        case .unreadable: "Claude Code's settings cannot be read"
        }
    }

    private var explanation: String {
        switch link.state {
        case .connected:
            "QuickQuota listens to its status line. Disconnecting puts your setting back as it was."
        case .notConnected:
            """
            Connect puts a short script in front of the status line command in ~/.claude/settings.json. \
            Your own status line keeps working. If you have none, Claude Code shows a short line with your limits. \
            Disconnect undoes it.
            """
        case .undone:
            "Something else has changed the status line in ~/.claude/settings.json. Connect again, and the new one keeps working too."
        case .unreadable(let reason):
            reason
        }
    }

    @ViewBuilder
    private var button: some View {
        switch link.state {
        case .connected: Button("Disconnect", action: link.disconnect)
        case .notConnected: Button("Connect", action: link.connect)
        case .undone:
            VStack(alignment: .trailing) {
                Button("Connect again", action: link.connect)
                Button("Disconnect", action: link.disconnect)
            }
        case .unreadable: Button("Try again", action: link.look)
        }
    }
}
