import Foundation
import Observation

/// The connection to Claude Code as the buttons see it.
@MainActor @Observable
final class ClaudeLink {
    private(set) var state: ClaudeConnection.State
    /// What went wrong with the last click, when the state does not say it already.
    private(set) var problem: String?
    @ObservationIgnored var onChange: () -> Void = {}

    private let connection: ClaudeConnection

    init(_ connection: ClaudeConnection) {
        self.connection = connection
        state = connection.state
    }

    func connect() { change { try connection.connect() } }

    func disconnect() { change { try connection.disconnect() } }

    /// Looks again. The setting belongs to Claude Code, so anyone may have changed it.
    func look() {
        state = connection.state
        problem = nil
    }

    private func change(_ action: () throws -> Void) {
        defer { onChange() }
        do {
            try action()
            look()
        } catch {
            look()
            if case .unreadable = state { return }
            problem = error.localizedDescription
        }
    }
}
