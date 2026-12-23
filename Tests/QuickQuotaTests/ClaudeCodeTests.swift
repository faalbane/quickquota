import Foundation
import os
import Testing
@testable import QuickQuota

struct ClaudeCodeTests {
    private let scratch: Scratch
    private let connection: ClaudeConnection
    private let clock = OSAllocatedUnfairLock(initialState: Date.noonish)

    init() throws {
        scratch = try Scratch()
        connection = ClaudeConnection(files: ClaudeFiles(home: scratch.home), app: scratch.url("bin/QuickQuota"))
    }

    private var source: ClaudeCode {
        ClaudeCode(tools: scratch.finder, connection: connection, now: { [clock] in clock.withLock { $0 } })
    }

    /// Counts how often it is started.
    private func claude(_ status: String, exit: Int = 0) throws {
        try scratch.tool("claude", "echo \"$*\" >> \"$HOME/calls\"\necho '\(status)'\nexit \(exit)")
    }

    private func save(used: Int) {
        let status = #"{"rate_limits":{"seven_day":{"used_percentage":\#(used),"resets_at":1798308000}}}"#
        _ = StatusLineCommand.save(Data(status.utf8), in: connection.files.limits, now: .noonish)
    }

    private var calls: [String] { ((try? scratch.text("calls")) ?? "").split(separator: "\n").map(String.init) }

    private static let subscriber = #"{"loggedIn":true,"authMethod":"claude.ai","subscriptionType":"max"}"#

    @Test func notInstalled() async {
        await #expect(throws: Problem.notInstalled) { try await source.limits() }
    }

    @Test func nothingIsStartedBeforeItIsConnected() async throws {
        try claude(Self.subscriber)
        await #expect(throws: Problem.notConnected) { try await source.limits() }
        #expect(calls.isEmpty)
    }

    @Test func aChangedStatusLineCountsAsNotConnected() async throws {
        try claude(Self.subscriber)
        try connection.connect()
        save(used: 41)
        try scratch.put("{}", at: ".claude/settings.json")
        await #expect(throws: Problem.notConnected) { try await source.limits() }
    }

    @Test func connectedAndWaitingForTheFirstNumbers() async throws {
        try claude(Self.subscriber)
        try connection.connect()
        await #expect(throws: Problem.waiting("Connected. The numbers come with Claude Code's next answer.")) { try await source.limits() }
    }

    @Test func signedOutIsSaidAndAskedAgainEveryTime() async throws {
        try claude(#"{"loggedIn":false,"authMethod":"none"}"#, exit: 1)
        try connection.connect()
        save(used: 41)
        let source = source
        for _ in 0..<2 { await #expect(throws: Problem.signedOut) { try await source.limits() } }
        #expect(calls == ["auth status", "auth status"])
        #expect(ClaudeLimits(in: connection.files.limits) == nil, "the next one to sign in may be somebody else")
    }

    @Test func anAPIKeyHasNoLimits() async throws {
        try claude(#"{"loggedIn":true,"authMethod":"api_key"}"#)
        try connection.connect()
        await #expect(throws: Problem.failed("Claude Code is not using a subscription, so it has no limits to show.")) { try await source.limits() }
    }

    @Test func limitsComeFromTheFileAndClaudeIsStartedOnceAnHour() async throws {
        try claude(Self.subscriber)
        try connection.connect()
        save(used: 41)
        let source = source
        for minutes in [0, 10, 59] {
            clock.withLock { $0 = .noonish + TimeInterval(minutes * 60) }
            let limits = try await source.limits()
            #expect(limits == Limits(windows: [LimitWindow(name: "Week", percentLeft: 59, resetsAt: Date(timeIntervalSince1970: 1_798_308_000))], plan: "Max", time: .noonish))
        }
        #expect(calls == ["auth status"])
        clock.withLock { $0 = .noonish + 61 * 60 }
        _ = try await source.limits()
        #expect(calls.count == 2)
    }

    @Test func aFailureIsNotTakenForSigningOut() async throws {
        try claude("Something went wrong.", exit: 1)
        try connection.connect()
        save(used: 41)
        #expect(try await source.limits().windows.count == 1)
        #expect(ClaudeLimits(in: connection.files.limits) != nil)
    }

    @Test func limitsCountEvenWhenTheToolIsNotFound() async throws {
        try connection.connect()
        save(used: 41)
        #expect(try await source.limits().windows.count == 1)
    }

    @Test func brokenSettingsAreExplained() async throws {
        try scratch.put("{", at: ".claude/settings.json")
        await #expect(throws: Problem.failed(ClaudeConnection.Refusal.notJSON.localizedDescription)) { try await source.limits() }
    }
}
