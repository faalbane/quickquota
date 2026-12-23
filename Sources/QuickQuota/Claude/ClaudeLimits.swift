import Foundation

/// The limits that Claude Code reported to its status line, and when they were true. This is all that
/// QuickQuota keeps of what Claude Code says there.
struct ClaudeLimits: Codable, Equatable, Sendable {
    struct Window: Codable, Equatable, Sendable {
        let usedPercentage: Double
        let resetsAt: Date?
    }

    let time: Date
    let fiveHour: Window?
    let sevenDay: Window?
    let spendLimit: Window?

    var windows: [LimitWindow] {
        [("5 hours", fiveHour), ("Week", sevenDay), ("Spending limit", spendLimit)].compactMap { name, window in
            window.map { LimitWindow(name: name, percentLeft: 100 - $0.usedPercentage, resetsAt: $0.resetsAt) }
        }
    }

    /// A status line for people who do not have one: "5 h 76% left, week 59% left".
    func statusLine(at now: Date) -> String {
        let names = ["5 hours": "5 h", "Week": "week", "Spending limit": "spending limit"]
        return windows.map { "\(names[$0.name] ?? $0.name) \(Wording.percent($0.at(now).percentLeft)) left" }.joined(separator: ", ")
    }
}

/// The file they are kept in.
extension ClaudeLimits {
    init?(in file: URL) {
        guard let data = try? Data(contentsOf: file), let limits = try? JSONDecoder.forAnswers.decode(Self.self, from: data) else { return nil }
        self = limits
    }

    func write(to file: URL) throws {
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        encoder.dateEncodingStrategy = .secondsSince1970
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try encoder.encode(self).write(to: file, options: .atomic)
    }
}
