import Foundation
import Testing
@testable import QuickQuota

struct OpenRouterTests {
    private let credits = LocalServer.Answer(body: #"{"data":{"total_credits":100,"total_usage":58.8}}"#)

    private func limits(_ answers: [String: LocalServer.Answer]) async throws -> Limits {
        let server = try await LocalServer(answers)
        return try await OpenRouter(keys: MemoryKeys("sk-test"), server: server.url).limits()
    }

    @Test func aKeyWithALimit() async throws {
        let server = try await LocalServer([
            "/api/v1/key": .init(body: #"{"data":{"label":"x","limit":25,"limit_remaining":16,"limit_reset":"monthly","usage":84}}"#),
            "/api/v1/credits": credits,
        ])
        let limits = try await OpenRouter(keys: MemoryKeys("sk-test"), server: server.url).limits()
        #expect(limits.windows.map(\.name) == ["Month"])
        #expect(limits.windows.first?.percentLeft == 64)
        #expect(limits.windows.first?.detail == "$16.00 of $25.00 left")
        #expect(limits.facts == ["$41.20 of credits left"])
        #expect(server.requests.count == 2)
        #expect(server.requests.allSatisfy { $0.contains("Authorization: Bearer sk-test\r\n") })
    }

    @Test func aKeyWithoutALimitShowsWhatItSpentAndNoPercentage() async throws {
        let limits = try await limits([
            "/api/v1/key": .init(body: #"{"data":{"limit":null,"limit_remaining":null,"usage_daily":1.2,"usage_weekly":9.4,"usage_monthly":32.1}}"#),
            "/api/v1/credits": .init(status: 403, body: #"{"error":{"code":403,"message":"Only management keys"}}"#),
        ])
        #expect(limits.windows.isEmpty)
        #expect(limits.facts == ["No limit on this key", "Spent $1.20 today, $9.40 this week, $32.10 this month"])
    }

    @Test func withoutAKeyNobodyIsAsked() async throws {
        let server = try await LocalServer([:])
        await #expect(throws: Problem.notConnected) { try await OpenRouter(keys: MemoryKeys(), server: server.url).limits() }
        #expect(server.requests.isEmpty)
    }

    @Test(arguments: [
        (401, "OpenRouter does not accept this key. Put a new one in Settings."),
        (429, "OpenRouter gets too many questions right now. QuickQuota will ask again later."),
        (503, "OpenRouter has a problem (503). QuickQuota will ask again later."),
    ])
    func refusals(status: Int, sentence: String) async {
        await #expect(throws: Problem.failed(sentence)) { try await limits(["/api/v1/key": .init(status: status)]) }
    }

    @Test func aStrangeAnswerIsNotTakenForNumbers() async {
        await #expect(throws: Problem.failed("OpenRouter answered in a way QuickQuota does not understand. A newer version of QuickQuota may help.")) {
            try await limits(["/api/v1/key": .init(body: "<html>")])
        }
    }

    @Test func theKeyDoesNotFollowARedirect() async throws {
        let elsewhere = try await LocalServer(["/api/v1/key": .init(body: #"{"data":{"limit":1,"limit_remaining":1}}"#)])
        await #expect(throws: Problem.failed("OpenRouter has a problem (302). QuickQuota will ask again later.")) {
            try await limits(["/api/v1/key": .init(status: 302, headers: "Location: \(elsewhere.url)/key\r\n")])
        }
        #expect(elsewhere.requests.isEmpty)
    }

    @Test(arguments: [
        ("daily", "Day", 35_700), ("weekly", "Week", 381_300), ("monthly", "Month", 726_900),
    ] as [(String, String, Double)])
    func limitsStartAgainAtMidnightUTC(reset: String, name: String, seconds: Double) throws {
        let key = try JSONDecoder.forAnswers.decode(OpenRouterKeyInfo.self, from: Data(#"{"limit":10,"limit_remaining":-1,"limit_reset":"\#(reset)"}"#.utf8))
        let window = try #require(key.windows(at: .noonish).first)
        #expect(window.name == name)
        #expect(window.resetsAt == .noonish + seconds)
        #expect(window.percentLeft == 0, "overspent is empty, not less than that")
    }

    @Test func aLimitThatNeverStartsAgain() throws {
        let key = try JSONDecoder.forAnswers.decode(OpenRouterKeyInfo.self, from: Data(#"{"limit":10,"limit_remaining":5,"limit_reset":null}"#.utf8))
        #expect(key.windows(at: .noonish) == [LimitWindow(name: "Key limit", percentLeft: 50, detail: "$5.00 of $10.00 left")])
    }

    @Test @MainActor func theKeyCanBeSavedAndRemoved() {
        let key = OpenRouterKey(MemoryKeys())
        var told: [Bool] = []
        key.onChange = { told.append($0) }
        key.look()
        #expect(!key.isSaved)
        key.save("sk-test")
        key.look()
        #expect(key.isSaved)
        key.remove()
        #expect(!key.isSaved)
        #expect(told == [true, false])
    }

    @Test @MainActor func aKeychainThatSaysNoIsExplained() {
        struct Locked: KeyStore {
            func read() throws(Problem) -> String? { throw .failed("It is locked.") }
            func save(_ key: String?) throws(Problem) { throw .failed("It is locked.") }
        }
        let key = OpenRouterKey(Locked())
        key.save("sk-test")
        #expect(key.problem == "It is locked.")
        #expect(!key.isSaved)
    }
}
