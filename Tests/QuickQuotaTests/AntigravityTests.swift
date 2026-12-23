import Foundation
import Testing
@testable import QuickQuota

struct AntigravityTests {
    private let scratch: Scratch

    init() throws { scratch = try Scratch() }

    private func limits() async throws -> Limits { try await Antigravity(tools: scratch.finder).limits() }

    @Test func readsTheGroups() async throws {
        try scratch.tool("agy", #"""
        [ "$*" = "usage --json" ] || exit 9
        cat <<'JSON'
        {"command":{"name":"usage","data":{"groups":[
          {"name":"Gemini models","buckets":[
            {"name":"Weekly limit","window":"weekly","remaining_fraction":0.68,"reset_time":"2026-12-28T20:05:00Z"},
            {"name":"Five hour limit","window":"5h","remaining_fraction":1}]},
          {"name":"Claude and GPT models","buckets":[
            {"name":"Five hour limit","window":"5h","remaining_fraction":0.081,"reset_time":"2026-12-23T14:45:00.5+00:00"}]}]}}}
        JSON
        """#)
        let limits = try await limits()
        #expect(limits.windows.map(\.group) == ["Gemini models", "Gemini models", "Claude and GPT models"])
        #expect(limits.windows.map(\.name) == ["Week", "5 hours", "5 hours"])
        #expect(limits.windows.map { Wording.percent($0.percentLeft) } == ["68%", "100%", "8%"])
        #expect(limits.windows[0].resetsAt == Date.noonish + (5 * 24 + 6) * 3600)
        #expect(limits.windows[1].resetsAt == nil)
        #expect(limits.windows[2].resetsAt == .noonish + 40 * 60)
        #expect(limits.facts.isEmpty)
    }

    @Test(arguments: [("12", "12"), ("\"12\"", "12"), ("1500", 1500.formatted()), ("null", nil), ("{\"of\": 3}", nil)] as [(String, String?)])
    func aLimitThatIsCountedIsAFact(amount: String, left: String?) throws {
        let answer = try answer(#"""
        {"command":{"data":{"groups":[{"name":"Models","buckets":[
          {"name":"Requests","window":"daily","remaining_amount":\#(amount)},{"window":"5h","remaining_fraction":0.5}]}]}}}
        """#)
        #expect(answer.windows.map(\.percentLeft) == [50], "the others still count")
        #expect(answer.facts == (left.map { ["Requests: \($0) left"] } ?? []))
    }

    @Test(arguments: [
        ("2026-12-23T14:45:00Z", 40), ("2026-12-23T14:45:00.123456789Z", 40), ("2026-12-23T15:45:00.5+01:00", 40),
        ("2026-12-23", nil), ("soon", nil), ("", nil),
    ] as [(String, Double?)])
    func resetTimesMayHaveFractionsOrBeNonsense(text: String, minutes: Double?) throws {
        let answer = try answer(#"{"command":{"data":{"groups":[{"buckets":[{"remaining_fraction":1,"reset_time":"\#(text)"}]}]}}}"#)
        #expect(answer.windows.map(\.resetsAt) == [minutes.map { .noonish + $0 * 60 }])
    }

    @Test func signedOut() async throws {
        try scratch.tool("agy", #"[ "$*" = "usage --json" ] && echo "not logged in" >&2; exit 1"#)
        await #expect(throws: Problem.signedOut) { try await limits() }
    }

    @Test func otherTroubleIsPassedOn() async throws {
        try scratch.tool("agy", #"[ "$*" = "login --status" ] && exit 0; echo "Error: no network" >&2; exit 1"#)
        await #expect(throws: Problem.failed("Antigravity said: Error: no network")) { try await limits() }
    }

    @Test func notInstalled() async {
        await #expect(throws: Problem.notInstalled) { try await limits() }
    }

    private func answer(_ json: String) throws -> AntigravityAnswer {
        try JSONDecoder.forAnswers.decode(AntigravityAnswer.self, from: Data(json.utf8))
    }

    @Test(arguments: [
        "{}", #"{"command":{}}"#, #"{"command":{"data":{"groups":[]}}}"#, #"{"command":{"data":{"groups":[{"name":"x"}]}}}"#,
        #"{"command":{"data":{"groups":[{"buckets":[{"name":"x","window":"5h"}]}]}}}"#,
    ])
    func missingPartsAreLeftOut(json: String) throws {
        let answer = try answer(json)
        #expect(answer.windows.isEmpty && answer.facts.isEmpty)
    }

    @Test func limitsForTheSameTimeKeepTheirOwnNames() throws {
        let windows = try answer(#"""
        {"command":{"data":{"groups":[{"name":"All","buckets":[
          {"name":"Pro","window":"5h","remaining_fraction":0.5},{"name":"Flash","window":"5h","remaining_fraction":0.6},
          {"window":"daily","remaining_fraction":0.7}]}]}}}
        """#).windows
        #expect(windows.map(\.name) == ["Pro", "Flash", "Limit"])
        #expect(windows.allSatisfy { $0.group == nil }, "one group needs no heading")
    }
}
