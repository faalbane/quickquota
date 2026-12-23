import Foundation

/// What `/api/v1/key` says. Amounts are in dollars.
struct OpenRouterKeyInfo: Decodable {
    let limit: Double?
    let limitRemaining: Double?
    let limitReset: String?
    let usageDaily: Double?
    let usageWeekly: Double?
    let usageMonthly: Double?

    func windows(at now: Date) -> [LimitWindow] {
        guard let limit, let limitRemaining else { return [] }
        let left = max(0, limitRemaining)
        let names = ["daily": "Day", "weekly": "Week", "monthly": "Month"]
        return [LimitWindow(
            name: limitReset.flatMap { names[$0] } ?? "Key limit",
            percentLeft: limit > 0 ? left / limit * 100 : 0,
            resetsAt: nextReset(after: now),
            detail: "\(Dollars.text(left)) of \(Dollars.text(limit)) left"
        )]
    }

    /// A key without a limit has nothing to run out of, only what it has spent.
    var facts: [String] {
        guard limit == nil else { return [] }
        let spent = [("today", usageDaily), ("this week", usageWeekly), ("this month", usageMonthly)]
            .compactMap { time, amount in amount.map { "\(Dollars.text($0)) \(time)" } }
        return ["No limit on this key"] + (spent.isEmpty ? [] : ["Spent \(spent.joined(separator: ", "))"])
    }

    /// Limits start again at midnight UTC: every day, on Mondays, or on the first of the month.
    private func nextReset(after now: Date) -> Date? {
        var calendar = Calendar(identifier: .iso8601)
        calendar.timeZone = .gmt
        let units: [String: Calendar.Component] = ["daily": .day, "weekly": .weekOfYear, "monthly": .month]
        return limitReset.flatMap { units[$0] }.flatMap { calendar.dateInterval(of: $0, for: now)?.end }
    }
}

/// What `/api/v1/credits` says.
struct OpenRouterCredits: Decodable {
    let totalCredits: Double
    let totalUsage: Double

    var fact: String { "\(Dollars.text(totalCredits - totalUsage)) of credits left" }
}

private enum Dollars {
    static func text(_ amount: Double) -> String {
        amount.formatted(.currency(code: "USD").locale(Locale(identifier: "en_US")))
    }
}
