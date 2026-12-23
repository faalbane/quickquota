import Foundation

/// What the first QuickQuota, which was never released, has left behind.
enum OldVersion {
    /// The providers that were on. Those that are gone now are left out. The file itself stays as it is.
    static func enabledProviders(home: URL) -> Set<Provider> {
        struct State: Decodable { let enabledProviders: [String] }
        let file = home.appendingPathComponent("Library/Application Support/QuickQuota/state.json")
        guard let data = try? Data(contentsOf: file), let state = try? JSONDecoder().decode(State.self, from: data) else { return [] }
        return Set(state.enabledProviders.compactMap(Provider.init))
    }
}
