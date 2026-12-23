import Foundation

/// How percentages and times are written, the same in every part of the app.
struct Wording: Sendable {
    var locale = Locale.autoupdatingCurrent
    var timeZone = TimeZone.autoupdatingCurrent

    static func percent(_ value: Double) -> String { "\(Int(value.rounded()))%" }

    /// "45 min", "2 h 10 min" or "3 d 4 h". Minutes are rounded up, so that no reset is promised too early.
    static func duration(_ seconds: TimeInterval) -> String {
        let minutes = max(1, Int((seconds / 60).rounded(.up)))
        let parts = minutes < 24 * 60
            ? [(minutes / 60, "h"), (minutes % 60, "min")]
            : [(minutes / (24 * 60), "d"), (minutes / 60 % 24, "h")]
        return parts.filter { $0.0 > 0 }.map { "\($0.0) \($0.1)" }.joined(separator: " ")
    }

    /// "14:05", or "Mon 14:05" and "3 Jan 14:05" when it is not today.
    func moment(_ date: Date, now: Date) -> String {
        [day(of: date, now: now), time(date)].compactMap(\.self).joined(separator: " ")
    }

    /// "resets in 2 h 10 min"
    func countdown(to reset: Date, now: Date) -> String {
        "resets in \(Self.duration(reset.timeIntervalSince(now)))"
    }

    /// "at 16:40", or "Mon at 16:40" when it is not today.
    func when(_ date: Date, now: Date) -> String {
        [day(of: date, now: now), "at", time(date)].compactMap(\.self).joined(separator: " ")
    }

    /// "just now", "4 min ago" or "as of 14:05"
    func age(of reading: Reading, now: Date) -> String? {
        switch reading {
        case .live(let limits):
            let seconds = now.timeIntervalSince(limits.time)
            return seconds < 60 ? "just now" : "\(Int(seconds / 60)) min ago"
        case .stale(let limits, _):
            return "as of \(moment(limits.time, now: now))"
        case .missing:
            return nil
        }
    }

    private var style: Date.FormatStyle { Date.FormatStyle(locale: locale, timeZone: timeZone) }

    private func time(_ date: Date) -> String { date.formatted(style.hour().minute()) }

    private func day(of date: Date, now: Date) -> String? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        if calendar.isDate(date, inSameDayAs: now) { return nil }
        let isClose = abs(date.timeIntervalSince(now)) < 6 * 24 * 60 * 60
        return date.formatted(isClose ? style.weekday(.abbreviated) : style.day().month(.abbreviated))
    }
}
