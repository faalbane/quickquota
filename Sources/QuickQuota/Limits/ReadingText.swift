import Foundation

/// The sentences for what is missing.
extension Problem {
    func sentence(about provider: Provider) -> String {
        switch self {
        case .signedOut: "You are not signed in to \(provider.name)."
        case .notInstalled: "\(provider.name) was not found on this Mac."
        case .notConnected where provider == .openrouter: "Add your API key to see what is left on it."
        case .notConnected: "Connect QuickQuota to see what is left."
        case .waiting(let text), .failed(let text): text
        }
    }

    /// In a word or two, for the menu.
    var short: String {
        switch self {
        case .signedOut: "not signed in"
        case .notInstalled: "not installed"
        case .notConnected: "not connected"
        case .waiting: "no numbers yet"
        case .failed: "no answer"
        }
    }
}

extension LimitWindow {
    /// "82% left, resets in 2 h 10 min"
    func summary(now: Date) -> String {
        let reset = resetsAt.map { Wording().countdown(to: $0, now: now) }
        return ["\(Wording.percent(percentLeft)) left", reset].compactMap(\.self).joined(separator: ", ")
    }
}

extension Reading {
    /// The provider's situation in one line, for the menu, the tiles and VoiceOver.
    func summary(now: Date) -> String {
        switch self {
        case .missing(let problem):
            return problem.short
        case .live(let limits), .stale(let limits, _):
            let numbers = limits.tightest?.summary(now: now) ?? "no limit"
            let age = Wording().age(of: self, now: now) ?? ""
            return "\(numbers), \(isStale ? age : "updated \(age)")"
        }
    }
}
