import Foundation
import Testing
@testable import QuickQuota

struct CodexTests {
    private let scratch: Scratch

    init() throws { scratch = try Scratch() }

    /// Behaves like the app server: says nothing useful before it was greeted, talks about other things in
    /// between, and leaves when its input is closed.
    private func codex(answers: String) throws {
        try scratch.tool("codex", """
        [ "$*" = app-server ] || exit 9
        expect() { read -r line; case "$line" in *"\\"method\\":\\"$1\\""*) ;; *) echo "Error: expected $1, got $line" >&2; exit 1 ;; esac; }
        expect initialize
        echo '{"method":"somethingElse/changed","params":{"status":"disabled"}}'
        echo '{"id":1,"result":{"userAgent":"codex"}}'
        expect initialized
        expect account/rateLimits/read
        echo '{"id":2,"method":"server/asks","params":{}}'
        \(answers)
        cat > /dev/null
        touch "\(scratch.url("left by itself").path)"
        """)
    }

    private func limits(patience: Int = 60) async throws -> Limits {
        try await Codex(tools: scratch.finder, patience: patience).limits()
    }

    @Test func asksInTheRightOrderAndLetsCodexLeave() async throws {
        try codex(answers: #"""
        echo '{"id":2,"result":{"rateLimits":{"limitId":"codex","limitName":null,"primary":{"usedPercent":18,"windowDurationMins":300,"resetsAt":1798042500},"secondary":{"usedPercent":39,"windowDurationMins":10080,"resetsAt":1798308000},"credits":{"hasCredits":true,"unlimited":false,"balance":"250"},"planType":"plus"},"rateLimitsByLimitId":null}}'
        """#)
        let limits = try await limits()
        #expect(limits.windows == [
            LimitWindow(name: "5 hours", percentLeft: 82, resetsAt: Date(timeIntervalSince1970: 1_798_042_500)),
            LimitWindow(name: "Week", percentLeft: 61, resetsAt: Date(timeIntervalSince1970: 1_798_308_000)),
        ])
        #expect(limits.plan == "Plus")
        #expect(limits.facts == ["250 credits left"])
        #expect(abs(limits.time.timeIntervalSinceNow) < 60)
        #expect(scratch.exists("left by itself"))
    }

    @Test(arguments: [
        (#"{"account":null,"requiresOpenaiAuth":true}"#, Problem.signedOut),
        (#"{"account":{"type":"apiKey"},"requiresOpenaiAuth":true}"#, .failed("Codex is signed in with an API key, which has no plan limits.")),
        (#"{"account":{"type":"chatgpt","planType":"plus"},"requiresOpenaiAuth":true}"#, .failed("Codex said: try later")),
    ])
    func asksWhoIsThereWhenRefused(account: String, problem: Problem) async throws {
        try codex(answers: """
        echo '{"id":2,"error":{"code":-32600,"message":"try later"}}'
        expect account/read
        echo '{"id":3,"result":\(account)}'
        """)
        await #expect(throws: problem) { try await limits() }
        #expect(scratch.exists("left by itself"))
    }

    @Test func notInstalled() async {
        await #expect(throws: Problem.notInstalled) { try await limits() }
    }

    @Test func quittingEarlyIsExplained() async throws {
        try scratch.tool("codex", "echo 'Error: config.toml is broken' >&2; exit 1")
        await #expect(throws: Problem.failed("Codex quit before it answered. It said: Error: config.toml is broken")) { try await limits() }
    }

    @Test func hangingIsNotWaitedForLong() async throws {
        try scratch.tool("codex", "exec sleep 60")
        await #expect(throws: Problem.failed("Codex did not answer within 1 seconds.")) { try await limits(patience: 1) }
    }

    private func decode(_ json: String) throws -> Limits {
        try JSONDecoder.forAnswers.decode(CodexAnswer.self, from: Data(json.utf8)).limits(at: .noonish)
    }

    @Test func modelsWithTheirOwnLimitsComeAfterTheMainOnes() throws {
        let limits = try decode(#"""
        {"rateLimits":{"limitId":"codex","primary":{"usedPercent":1}},"rateLimitsByLimitId":{
          "a_model":{"limitName":"Codex Mini","primary":{"usedPercent":50,"windowDurationMins":1440}},
          "codex":{"limitId":"codex","primary":{"usedPercent":20,"windowDurationMins":300}}}}
        """#)
        #expect(limits.windows == [
            LimitWindow(name: "5 hours", percentLeft: 80),
            LimitWindow(group: "Codex Mini", name: "Day", percentLeft: 50),
        ])
    }

    @Test func accountsWithoutWindows() throws {
        let company = try decode(#"""
        {"rateLimits":{"primary":null,"secondary":null,"planType":"ent26","credits":{"hasCredits":false,"unlimited":true,"balance":null},
          "individualLimit":{"limit":"100","used":"25","remainingPercent":75,"resetsAt":1798308000}}}
        """#)
        #expect(company.windows.map(\.name) == ["Spending limit"])
        #expect(company.windows.map(\.percentLeft) == [75])
        #expect(company.facts == ["Unlimited credits"])
        #expect(company.plan == nil, "nobody knows what ent26 is")
        #expect(try decode(#"{"rateLimits":{}}"#).windows.isEmpty)
    }

    @Test(arguments: [(15, "15 min"), (60, "1 hour"), (299, "5 hours"), (1440, "Day"), (4320, "3 days"), (10080, "Week"), (43200, "Month")] as [(Int, String)])
    func windowsAreNamedByTheirLength(minutes: Int, name: String) throws {
        let limits = try decode(#"{"rateLimits":{"primary":{"usedPercent":0,"windowDurationMins":\#(minutes)}}}"#)
        #expect(limits.windows.first?.name == name)
    }
}
