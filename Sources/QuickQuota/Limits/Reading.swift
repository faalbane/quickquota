import Foundation

/// Why there are no numbers, or no new ones.
enum Problem: Error, Equatable, Sendable {
    case signedOut
    case notInstalled
    case notConnected
    /// Nothing is wrong. The numbers just have not arrived yet.
    case waiting(String)
    /// What happened and what to do about it, in plain words.
    case failed(String)
}

/// What can honestly be said about a provider at one moment.
enum Reading: Equatable, Sendable {
    case live(Limits)
    /// Numbers that may have changed since. The reason says why there are no newer ones, if something went wrong.
    case stale(Limits, reason: String?)
    case missing(Problem)

    /// - Parameter freshFor: how old numbers may get and still count as live.
    init(limits: Limits?, problem: Problem?, now: Date, freshFor: TimeInterval) {
        switch (limits?.at(now), problem) {
        case (let limits?, nil), (let limits?, .waiting):
            let isFresh = now.timeIntervalSince(limits.time) <= freshFor
            self = isFresh ? .live(limits) : .stale(limits, reason: nil)
        case (let limits?, .failed(let reason)):
            self = .stale(limits, reason: reason)
        case (_, let problem?):
            self = .missing(problem)
        case (nil, nil):
            self = .missing(.waiting("Asking for your limits…"))
        }
    }

    var limits: Limits? {
        switch self {
        case .live(let limits), .stale(let limits, _): limits
        case .missing: nil
        }
    }

    var isStale: Bool {
        if case .stale = self { true } else { false }
    }
}
