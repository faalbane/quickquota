import Foundation
import Testing
@testable import QuickQuota

/// Runs the setting the way Claude Code does, with a few lines of shell in the place of the app.
struct ClaudeScriptTests {
    /// With line breaks at the end, a quote, a dollar sign and a percent sign, all of which have to survive.
    private static let status = "{\"model\":\"it's $5 or 5%s\"}\n\n"

    private let scratch: Scratch
    private let connection: ClaudeConnection

    init() throws {
        scratch = try Scratch()
        connection = ClaudeConnection(files: ClaudeFiles(home: scratch.home), app: scratch.url("bin/QuickQuota"))
        try scratch.put(Self.status, at: "status.json")
    }

    private func connect(to own: String? = nil) throws {
        if let own { try scratch.put("{\"statusLine\": {\"type\": \"command\", \"command\": \(JSONText.quoted(own))}}", at: ".claude/settings.json") }
        try connection.connect()
    }

    private func statusLine() async throws -> ToolAnswer {
        let command = try #require(ClaudeSettings(Data(scratch.text(".claude/settings.json").utf8))?.command)
        return try await scratch.shell(#"/bin/sh -c "$1" < "$HOME/status.json""#, command)
    }

    private func app(_ script: String) throws {
        try scratch.tool("QuickQuota", "[ \"$*\" = --save-claude-limits ] || exit 9\ncat > \"$HOME/saved\"\n\(script)")
    }

    @Test func aPersonsOwnCommandGetsTheSameInputAndItsOutputIsShown() async throws {
        try app("echo 'not for the status line'; echo 'nor this' >&2")
        try scratch.put("#!/bin/sh\ncat > \"$HOME/mine\"\nprintf 'my \\033[32mline\\033[0m\\nsecond'\nexit 4\n", at: "my line.sh", mode: 0o755)
        try connect(to: #"~/"my line.sh" && echo "it's never here""#)
        let answer = try await statusLine()
        #expect(String(decoding: answer.output, as: UTF8.self) == "my \u{1B}[32mline\u{1B}[0m\nsecond")
        #expect(answer.errors.isEmpty)
        #expect(answer.status == 4)
        #expect(try scratch.text("mine") == Self.status)
        #expect(await eventually { (try? scratch.text("saved")) == Self.status })
    }

    @Test(arguments: [
        ("echo one; echo two # a note", "one\ntwo\n"),
        ("cat >/dev/null\nif true; then printf '%s\\n' 'a \"b\" \\d'; fi", "a \"b\" \\d\n"),
        ("cat <<X\n$((1 + 1))\nX", "2\n"),
        ("exec echo gone", "gone\n"),
        ("echo one \\", "one\n"),
        ("wc -l | tr -d ' '", "2\n"),
    ])
    func anyCommandWorksAsBefore(own: String, output: String) async throws {
        try app("")
        try connect(to: own)
        #expect(try await String(decoding: statusLine().output, as: UTF8.self) == output)
    }

    @Test func withoutACommandTheAppsOwnLineIsShown() async throws {
        try app("echo '5 h 76% left'")
        try connect()
        let answer = try await statusLine()
        #expect(String(decoding: answer.output, as: UTF8.self) == "5 h 76% left\n")
        #expect(answer.status == 0)
        #expect(try scratch.text("saved") == Self.status)
    }

    @Test(arguments: ["bin", "Library/Application Support/QuickQuota"])
    func aPersonsOwnCommandStillRunsWhenQuickQuotaIsGone(folder: String) async throws {
        try app("")
        try connect(to: "cat")
        try FileManager.default.removeItem(at: scratch.url(folder))
        let answer = try await statusLine()
        #expect(answer.output == Data(Self.status.utf8))
        #expect(answer.status == 0)
    }

    @Test func nothingIsShownWhenTheAppIsGoneAndThereWasNoCommand() async throws {
        try connect()
        let answer = try await statusLine()
        #expect(answer.output.isEmpty && answer.errors.isEmpty)
        #expect(answer.status == 0)
    }

    @Test func aSlowAppDoesNotHoldUpTheStatusLine() async throws {
        try app("while [ ! -e \"$HOME/go\" ]; do sleep 0.1; done; echo late > \"$HOME/done\"")
        // Reads to the end, which only comes when nobody else holds on to the pipe.
        try connect(to: "wc -c >/dev/null; echo mine")
        #expect(try await statusLine().output == Data("mine\n".utf8))
        #expect(!scratch.exists("done"), "the app is still at it")
        try scratch.put("", at: "go")
        #expect(await eventually { scratch.exists("done") })
    }
}
