import Foundation

/// Answers at once with made-up numbers.
struct DemoSource: LimitSource {
    let answer: @Sendable (_ now: Date) -> Limits

    func limits() async throws(Problem) -> Limits { answer(Date()) }

    /// One limit is low, and Claude Code has not been used for a while.
    static let all: [Provider: any LimitSource] = [
        .codex: DemoSource { now in
            Limits(windows: [
                LimitWindow(name: "5 hours", percentLeft: 82, resetsAt: now + 2 * hour + 10 * minute),
                LimitWindow(name: "Week", percentLeft: 61, resetsAt: now + 3 * day + 4 * hour),
            ], plan: "Plus", time: now)
        },
        .claude: DemoSource { now in
            Limits(windows: [
                LimitWindow(name: "5 hours", percentLeft: 44, resetsAt: now + hour + 35 * minute),
                LimitWindow(name: "Week", percentLeft: 73, resetsAt: now + 4 * day + 2 * hour),
            ], plan: "Max", time: now - 26 * minute)
        },
        .antigravity: DemoSource { now in
            Limits(windows: [
                LimitWindow(group: "Gemini models", name: "5 hours", percentLeft: 91, resetsAt: now + 4 * hour + 5 * minute),
                LimitWindow(group: "Gemini models", name: "Week", percentLeft: 68, resetsAt: now + 5 * day + 6 * hour),
                LimitWindow(group: "Claude and GPT models", name: "5 hours", percentLeft: 8, resetsAt: now + 40 * minute),
                LimitWindow(group: "Claude and GPT models", name: "Week", percentLeft: 24, resetsAt: now + 5 * day + 6 * hour),
            ], time: now - 2 * minute)
        },
        .openrouter: DemoSource { now in
            Limits(windows: [
                LimitWindow(name: "Month", percentLeft: 64, resetsAt: now + 8 * day + 13 * hour, detail: "$16.00 of $25.00 left"),
            ], facts: ["$41.20 of credits left"], time: now)
        },
    ]

    private static let minute: TimeInterval = 60
    private static let hour = 60 * minute
    private static let day = 24 * hour
}
