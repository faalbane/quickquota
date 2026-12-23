import Foundation
import Testing
@testable import QuickQuota

struct ClaudeLimitsTests {
    private let scratch: Scratch

    init() throws { scratch = try Scratch() }

    private var file: URL { scratch.url("support/claude-limits.json") }

    /// What Claude Code sends: a lot more than the limits.
    private func status(_ limits: String, cache: String = "null") -> Data {
        Data(#"{"session_id":"abc","cwd":"/Users/sam/secret","cost":{"total_cost_usd":1.2},"prompt_cache":\#(cache),"rate_limits":{\#(limits)}}"#.utf8)
    }

    private func save(_ status: Data, at now: Date = .noonish) -> String? { StatusLineCommand.save(status, in: file, now: now) }

    @Test func keepsTheLimitsAndNothingElse() throws {
        let line = save(status(#""five_hour":{"used_percentage":23.5,"resets_at":1798042500},"seven_day":{"used_percentage":41.2,"resets_at":1798308000}"#))
        #expect(line == "5 h 77% left, week 59% left")
        #expect(try String(contentsOf: file, encoding: .utf8) == """
        {
          "five_hour" : {
            "resets_at" : 1798042500,
            "used_percentage" : 23.5
          },
          "seven_day" : {
            "resets_at" : 1798308000,
            "used_percentage" : 41.2
          },
          "time" : 1798034700
        }
        """)
        let limits = try #require(ClaudeLimits(in: file))
        #expect(limits.time == .noonish)
        #expect(limits.windows == [
            LimitWindow(name: "5 hours", percentLeft: 76.5, resetsAt: Date(timeIntervalSince1970: 1_798_042_500)),
            LimitWindow(name: "Week", percentLeft: 58.8, resetsAt: Date(timeIntervalSince1970: 1_798_308_000)),
        ])
    }

    @Test(arguments: ["", "not json", "{}", #"{"rate_limits":null}"#, #"{"rate_limits":{}}"#, #"{"model":{"id":"x"}}"#])
    func aStatusWithoutLimitsChangesNothing(text: String) {
        #expect(save(Data(text.utf8)) == nil)
        #expect(!FileManager.default.fileExists(atPath: file.path))
    }

    @Test func aLimitWhoseTimeHasComeIsRememberedAsFull() throws {
        _ = save(status(#""five_hour":{"used_percentage":90,"resets_at":1798034760},"seven_day":{"used_percentage":41,"resets_at":1798308000}"#))
        // Two minutes later the five hours are over, and Claude Code no longer mentions them.
        let later = Date.noonish + 120
        #expect(save(status(#""seven_day":{"used_percentage":42,"resets_at":1798308000}"#), at: later) == "5 h 100% left, week 58% left")
        #expect(try #require(ClaudeLimits(in: file)).windows.map { $0.at(later).percentLeft } == [100, 58])
    }

    @Test func aLimitThatIsLeftOutForAnotherReasonIsForgotten() {
        _ = save(status(#""five_hour":{"used_percentage":90,"resets_at":1798042500},"seven_day":{"used_percentage":41,"resets_at":1798308000}"#))
        let line = save(status(#""spend_limit":{"used_percentage":10,"resets_at":1798308000}"#), at: .noonish + 60)
        #expect(line == "spending limit 90% left", "somebody else has signed in")
    }

    @Test func theAgeIsThatOfTheLastAnswerAndNotOfTheLastRepeat() throws {
        let expires = Int(Date.noonish.timeIntervalSince1970) + 60
        _ = save(status(#""seven_day":{"used_percentage":41,"resets_at":1798308000}"#, cache: #"{"ttl":"5m","expires_at":\#(expires)}"#))
        #expect(ClaudeLimits(in: file)?.time == .noonish - 240)
        // An idle session repeats old numbers after a busy one has sent new ones.
        _ = save(status(#""seven_day":{"used_percentage":50,"resets_at":1798308000}"#, cache: #"{"ttl":"1h","expires_at":\#(expires + 3500)}"#))
        _ = save(status(#""seven_day":{"used_percentage":41,"resets_at":1798308000}"#, cache: #"{"ttl":"5m","expires_at":\#(expires)}"#), at: .noonish + 30)
        #expect(ClaudeLimits(in: file)?.windows.map(\.percentLeft) == [50])
        #expect(ClaudeLimits(in: file)?.time == .noonish - 40)
    }

    @Test func lessUseCountsWhenItIsNewer() {
        let expires = Int(Date.noonish.timeIntervalSince1970) + 360
        func week(_ used: Int, isNext: Bool = false, cache: String = "null") -> Data {
            status("\"seven_day\":{\"used_percentage\":\(used),\"resets_at\":\(1_798_308_000 + (isNext ? 604_800 : 0))}", cache: cache)
        }
        _ = save(week(50))
        #expect(save(week(41), at: .noonish + 60) == "week 50% left", "without a date, less of the same week is old news")
        #expect(save(week(10, cache: #"{"ttl":"5m","expires_at":\#(expires)}"#), at: .noonish + 60) == "week 90% left", "a bigger plan")
        #expect(save(week(2, isNext: true), at: .noonish + 120) == "week 98% left", "the next week")
    }

    @Test(arguments: [#"{"ttl":"2h","expires_at":1798034700}"#, #"{"ttl":"5m","expires_at":null}"#, #"{"ttl":"5m","expires_at":1799999999}"#, "7"])
    func withoutAUsableCacheTheAgeIsNow(cache: String) {
        _ = save(status(#""seven_day":{"used_percentage":41,"resets_at":1798308000}"#, cache: cache))
        #expect(ClaudeLimits(in: file)?.time == .noonish)
    }

    @Test(arguments: ["null", #"{"ttl":"5m","expires_at":1798034900}"#])
    func limitsFromTheFutureDoNotStandInTheWay(cache: String) {
        _ = save(status(#""seven_day":{"used_percentage":50,"resets_at":1798308000}"#), at: .noonish + 86_400)
        // Now the clock is right again.
        #expect(save(status(#""seven_day":{"used_percentage":41,"resets_at":1798308000}"#, cache: cache)) == "week 59% left")
    }

    @Test func theSameLimitsAreNotWrittenAgain() throws {
        let same = status(#""seven_day":{"used_percentage":41,"resets_at":1798308000}"#)
        _ = save(same, at: .noonish + 0.2)
        let longAgo = Date(timeIntervalSince1970: 1_000_000_000)
        try FileManager.default.setAttributes([.modificationDate: longAgo], ofItemAtPath: file.path)
        _ = save(same, at: .noonish + 0.7)
        #expect(try FileManager.default.attributesOfItem(atPath: file.path)[.modificationDate] as? Date == longAgo)
    }

    @Test @MainActor func newLimitsAreNoticedAndOtherFilesAreNot() async throws {
        var seen: [ClaudeLimits] = []
        let watcher = try #require(ClaudeLimitsWatcher(file) { seen.append($0) })
        try scratch.put("x", at: "support/another file")
        _ = save(status(#""seven_day":{"used_percentage":41,"resets_at":1798308000}"#))
        _ = save(status(#""seven_day":{"used_percentage":42,"resets_at":1798308000}"#), at: .noonish + 1)
        #expect(await eventually { !seen.isEmpty })
        #expect(seen.map { $0.windows.map(\.percentLeft) } == [[58]], "both came at once, so the file is read once")
        try scratch.put("y", at: "support/another file 2")
        try await Task.sleep(for: .seconds(1))
        #expect(seen.count == 1)
        withExtendedLifetime(watcher) {}
    }
}
