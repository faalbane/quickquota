import os

/// A Keychain that is only a variable, for the demo and the tests.
final class MemoryKeys: KeyStore {
    private let key: OSAllocatedUnfairLock<String?>

    init(_ key: String? = nil) { self.key = OSAllocatedUnfairLock(initialState: key) }

    func read() -> String? { key.withLock { $0 } }
    func save(_ key: String?) { self.key.withLock { $0 = key } }
}
