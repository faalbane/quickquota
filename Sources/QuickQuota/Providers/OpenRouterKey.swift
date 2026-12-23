import Observation

/// The OpenRouter key as Settings sees it. The key itself is never shown again.
@MainActor @Observable
final class OpenRouterKey {
    private(set) var isSaved = false
    private(set) var problem: String?
    @ObservationIgnored var onChange: (_ isSaved: Bool) -> Void = { _ in }

    private let store: any KeyStore

    init(_ store: any KeyStore) { self.store = store }

    /// Looks whether there is a key.
    func look() {
        attempt { () throws(Problem) in isSaved = try store.read() != nil }
    }

    func save(_ key: String) { change(to: key) }

    func remove() { change(to: nil) }

    private func change(to key: String?) {
        attempt { () throws(Problem) in
            try store.save(key)
            isSaved = key != nil
            onChange(isSaved)
        }
    }

    private func attempt(_ action: () throws(Problem) -> Void) {
        do {
            try action()
            problem = nil
        } catch {
            if case .failed(let reason) = error { problem = reason }
        }
    }
}
