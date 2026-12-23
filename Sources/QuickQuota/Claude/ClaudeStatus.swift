import Foundation

/// The parts of Claude Code's status that are looked at: https://code.claude.com/docs/en/statusline
struct ClaudeStatus {
    private let limits: RateLimits
    /// When the last answer came, and the limits with it. Versions before 2.1.251 do not say.
    private let lastAnswer: Date?

    /// Nil when there are no limits in it: before the first answer in a session, and without a subscription.
    init?(_ data: Data) {
        guard let limits = try? JSONDecoder.forAnswers.decode(WithLimits.self, from: data).rateLimits else { return nil }
        self.limits = limits
        lastAnswer = (try? JSONDecoder.forAnswers.decode(WithCache.self, from: data))?.promptCache?.lastAnswer
    }

    /// What is known now that this status has come in. Several sessions can run at the same time, and an idle
    /// one repeats what it heard long ago.
    func limits(after known: ClaudeLimits?, now: Date) -> ClaudeLimits {
        // One from the future was kept while the clock was wrong, and nothing would count as newer for a long time.
        let known = known.flatMap { $0.time > now ? nil : $0 }
        // Whole seconds, so that the same limits are the same after they have been in a file.
        let time = Date(timeIntervalSince1970: min(lastAnswer ?? now, now).timeIntervalSince1970.rounded(.down))
        if let known, lastAnswer == nil ? isLower(than: known) : time < known.time { return known }
        // Claude Code leaves a limit out once its reset time has passed, and the known one then says that it is
        // full. One that is left out for any other reason does not count any more.
        func over(_ window: ClaudeLimits.Window?) -> ClaudeLimits.Window? {
            window.flatMap { ($0.resetsAt ?? .distantFuture) <= now ? $0 : nil }
        }
        return ClaudeLimits(
            time: time,
            fiveHour: limits.fiveHour ?? over(known?.fiveHour),
            sevenDay: limits.sevenDay ?? over(known?.sevenDay),
            spendLimit: limits.spendLimit ?? over(known?.spendLimit)
        )
    }

    /// What has been used only grows until the limit starts again, so less of it is older news.
    private func isLower(than known: ClaudeLimits) -> Bool {
        [(limits.fiveHour, known.fiveHour), (limits.sevenDay, known.sevenDay), (limits.spendLimit, known.spendLimit)].contains { new, known in
            guard let new, let known else { return false }
            return new.resetsAt == known.resetsAt && new.usedPercentage < known.usedPercentage
        }
    }
}

private struct RateLimits: Decodable {
    let fiveHour: ClaudeLimits.Window?
    let sevenDay: ClaudeLimits.Window?
    let spendLimit: ClaudeLimits.Window?
}

/// Every answer keeps the cache alive for a fixed time, so the end of that time tells when the answer was.
private struct PromptCache: Decodable {
    let ttl: String
    let expiresAt: Date

    var lastAnswer: Date? { ["5m": 300, "1h": 3600][ttl].map { expiresAt.addingTimeInterval(-$0) } }
}

/// Two of them, so that a surprise in the cache does not cost the limits.
private struct WithLimits: Decodable { let rateLimits: RateLimits? }
private struct WithCache: Decodable { let promptCache: PromptCache? }
