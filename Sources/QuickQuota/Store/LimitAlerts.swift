import Foundation

/// Something worth interrupting a person for.
struct LimitAlert: Equatable, Sendable {
    let title: String
    let text: String
}

/// Decides when to say that a limit is low, or full again. Low is said once, until there is plenty again.
struct LimitAlerts {
    private static let threshold = 10.0
    /// Far enough above the threshold not to go back and forth.
    private static let plenty = 20.0

    private struct Limit: Hashable {
        let provider: Provider
        let group: String?
        let name: String
    }

    /// The limits that have been announced as low.
    private var low: Set<Limit> = []

    mutating func check(_ windows: [LimitWindow], of provider: Provider, now: Date, wording: Wording = Wording()) -> [LimitAlert] {
        func limit(_ window: LimitWindow) -> Limit { Limit(provider: provider, group: window.group, name: window.name) }
        func text(_ window: LimitWindow) -> String { [window.group, window.name].compactMap(\.self).joined(separator: ", ") }

        let lows = windows.filter { $0.percentLeft <= Self.threshold && low.insert(limit($0)).inserted }.map { window in
            let reset = window.resetsAt.map { ", resets \(wording.when($0, now: now))" } ?? ""
            return LimitAlert(title: "\(provider.shortName): \(Wording.percent(window.percentLeft)) left\(reset)", text: text(window))
        }
        let recovered = windows.filter { $0.percentLeft > Self.plenty && low.remove(limit($0)) != nil }
        // Not good news yet as long as another limit of the same provider is low.
        guard let full = recovered.first(where: { $0.percentLeft >= 100 }), !low.contains(where: { $0.provider == provider }) else { return lows }
        return lows + [LimitAlert(title: "\(provider.shortName) is back to full", text: text(full))]
    }
}
