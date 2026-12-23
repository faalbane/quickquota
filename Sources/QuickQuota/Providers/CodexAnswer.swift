import Foundation

/// What Codex answers to `account/rateLimits/read`. The full shape: `codex app-server generate-json-schema --out <folder>`.
struct CodexAnswer: Decodable {
    struct Snapshot: Decodable {
        let limitId: String?
        let limitName: String?
        let planType: String?
        let primary: Window?
        let secondary: Window?
        /// A cap on spending that some company accounts have instead of the other two.
        let individualLimit: Spending?
        let credits: Credits?
    }

    struct Window: Decodable {
        let usedPercent: Double
        let windowDurationMins: Double?
        let resetsAt: Date?
    }

    struct Spending: Decodable {
        let limit: String
        let remainingPercent: Double
        let resetsAt: Date
    }

    struct Credits: Decodable {
        let hasCredits: Bool
        let unlimited: Bool
        let balance: String?
    }

    let rateLimits: Snapshot
    /// The same again, with a snapshot for every model that has limits of its own.
    let rateLimitsByLimitId: [String: Snapshot]?

    func limits(at time: Date) -> Limits {
        var others = rateLimitsByLimitId ?? [:]
        let main = others.removeValue(forKey: rateLimits.limitId ?? "codex") ?? rateLimits
        let windows = main.windows(group: nil)
            + others.sorted { $0.key < $1.key }.flatMap { $0.value.windows(group: $0.value.limitName ?? $0.key) }
        return Limits(windows: windows, plan: main.planType.flatMap(Self.plan), facts: [main.credits?.fact].compactMap(\.self), time: time)
    }

    /// Only the plans people know by name. The others have names like `ent26`.
    private static func plan(_ code: String) -> String? {
        ["free", "go", "plus", "pro", "team", "business", "enterprise", "edu"].contains(code) ? code.capitalized : nil
    }
}

extension CodexAnswer.Snapshot {
    func windows(group: String?) -> [LimitWindow] {
        var windows = [primary, secondary].compactMap(\.self).map {
            LimitWindow(group: group, name: $0.name, percentLeft: 100 - $0.usedPercent, resetsAt: $0.resetsAt)
        }
        if let individualLimit, individualLimit.limit != "unlimited" {
            windows.append(LimitWindow(
                group: group, name: "Spending limit", percentLeft: individualLimit.remainingPercent, resetsAt: individualLimit.resetsAt
            ))
        }
        return windows
    }
}

extension CodexAnswer.Window {
    var name: String {
        guard let windowDurationMins else { return "Limit" }
        let hours = Int((windowDurationMins / 60).rounded())
        return switch hours {
        case ..<1: "\(Int(windowDurationMins)) min"
        case 1: "1 hour"
        case 24: "Day"
        case 7 * 24: "Week"
        case 28 * 24...31 * 24: "Month"
        case ..<48: "\(hours) hours"
        default: "\(hours / 24) days"
        }
    }
}

extension CodexAnswer.Credits {
    var fact: String? {
        if unlimited { return "Unlimited credits" }
        guard hasCredits, let balance, let amount = Double(balance), amount > 0 else { return nil }
        return "\(amount.formatted(.number.precision(.fractionLength(0...2)))) credits left"
    }
}

/// What Codex answers to `account/read`. Only the kind of account is looked at.
struct CodexAccount: Decodable {
    struct Account: Decodable { let type: String }

    let account: Account?
    let requiresOpenaiAuth: Bool

    /// Why this account has no limits to show, when that is the reason.
    var problem: Problem? {
        switch account?.type {
        case nil: requiresOpenaiAuth ? .signedOut : .failed("Codex is set up for another service, which has no plan limits.")
        case "chatgpt": nil
        case "apiKey": .failed("Codex is signed in with an API key, which has no plan limits.")
        default: .failed("Codex is signed in to a service that has no plan limits.")
        }
    }
}
