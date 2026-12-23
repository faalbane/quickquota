import Foundation
import Security

/// Where the OpenRouter key is kept.
protocol KeyStore: Sendable {
    func read() throws(Problem) -> String?
    /// Nil removes the key.
    func save(_ key: String?) throws(Problem)
}

/// The person's login Keychain.
struct Keychain: KeyStore {
    private let item: [String: any Sendable] = [
        kSecClass as String: kSecClassGenericPassword as String,
        kSecAttrService as String: "co.nextuptechnologies.quickquota",
        kSecAttrAccount as String: "OpenRouter API key",
    ]

    func read() throws(Problem) -> String? {
        var result: CFTypeRef?
        let status = SecItemCopyMatching(item.merging([kSecReturnData as String: true]) { $1 } as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = result as? Data else { throw problem("give QuickQuota the key", status) }
        return String(decoding: data, as: UTF8.self)
    }

    func save(_ key: String?) throws(Problem) {
        guard let key else {
            let status = SecItemDelete(item as CFDictionary)
            guard status == errSecSuccess || status == errSecItemNotFound else { throw problem("remove the key", status) }
            return
        }
        let value: [String: any Sendable] = [kSecValueData as String: Data(key.utf8)]
        var status = SecItemUpdate(item as CFDictionary, value as CFDictionary)
        if status == errSecItemNotFound { status = SecItemAdd(item.merging(value) { $1 } as CFDictionary, nil) }
        guard status == errSecSuccess else { throw problem("save the key", status) }
    }

    private func problem(_ action: String, _ status: OSStatus) -> Problem {
        let reason = SecCopyErrorMessageString(status, nil) as String? ?? "error \(status)"
        return .failed("The Keychain could not \(action): \(reason)")
    }
}
