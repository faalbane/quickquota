import Foundation

/// One limit of a provider: how much of it is left, and when it starts again.
struct LimitWindow: Equatable, Sendable {
    /// What the limit covers, when a provider has separate ones for different models.
    let group: String?
    let name: String
    /// From 0 to 100.
    let percentLeft: Double
    let resetsAt: Date?
    /// The same in other words, such as "$16.00 of $25.00 left".
    let detail: String?

    init(group: String? = nil, name: String, percentLeft: Double, resetsAt: Date? = nil, detail: String? = nil) {
        self.group = group
        self.name = name
        self.percentLeft = min(max(percentLeft, 0), 100)
        self.resetsAt = resetsAt
        self.detail = detail
    }

    /// A limit whose reset time has passed is full again, whatever was last heard about it.
    func at(_ now: Date) -> LimitWindow {
        guard let resetsAt, resetsAt <= now else { return self }
        return LimitWindow(group: group, name: name, percentLeft: 100)
    }
}

/// What a provider said about its limits, and when that was true.
struct Limits: Equatable, Sendable {
    var windows: [LimitWindow]
    var plan: String?
    /// Short sentences to show with the limits, such as the credits that are left.
    var facts: [String] = []
    var time: Date

    /// The limit that is reached first.
    var tightest: LimitWindow? { windows.min { $0.percentLeft < $1.percentLeft } }

    func at(_ now: Date) -> Limits {
        var limits = self
        limits.windows = windows.map { $0.at(now) }
        return limits
    }
}
