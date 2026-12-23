import Foundation
import Testing
@testable import QuickQuota

struct ToolFinderTests {
    private let scratch: Scratch

    init() throws { scratch = try Scratch() }

    private func finder(shell: String? = nil, shellTime: Duration = .seconds(60)) throws -> ToolFinder {
        let folders = [scratch.url("bin"), scratch.url("other")]
        let shell = try shell.map { try scratch.put("#!/bin/sh\n\($0)\n", at: "shell", mode: 0o755) }
        return ToolFinder(usualFolders: { folders }, shell: shell, shellTime: shellTime, environment: scratch.environment)
    }

    @Test func looksInTheUsualFoldersEveryTime() async throws {
        let finder = try finder()
        #expect(await finder.find(.codex) == nil)
        let tool = try scratch.put("", at: "other/codex", mode: 0o755)
        #expect(await finder.find(.codex)?.url.path == tool.path)
    }

    @Test func skipsWhatCannotRun() async throws {
        try scratch.put("", at: "bin/codex", mode: 0o644)
        try FileManager.default.createDirectory(at: scratch.url("bin/claude"), withIntermediateDirectories: true)
        let finder = try finder()
        #expect(await finder.find(.codex) == nil)
        #expect(await finder.find(.claude) == nil)
    }

    @Test func believesTheShellFirstAndAsksItOnce() async throws {
        try scratch.tool("codex", "")
        let odd = try scratch.put("", at: "odd place/codex", mode: 0o755)
        let finder = try finder(shell: "echo asked >> '\(scratch.url("log").path)'; echo Welcome; echo '\(odd.path)'; echo PATH=/from/shell:/usr/bin")
        #expect(await finder.find(.codex)?.url.path == odd.path)
        #expect(await finder.find(.agy) == nil)
        #expect(await finder.find(.codex)?.environment["PATH"] == [scratch.url("odd place").path, "/from/shell", "/usr/bin", scratch.url("bin").path, scratch.url("other").path].joined(separator: ":"))
        #expect(try scratch.text("log") == "asked\n")
    }

    @Test func aShellThatHangsIsNotWaitedForLong() async throws {
        try scratch.tool("codex", "")
        let finder = try finder(shell: "trap '' TERM; while :; do sleep 0.1; done", shellTime: .milliseconds(200))
        #expect(await finder.find(.codex) != nil)
    }

    @Test func whatThePersonPickedWinsAsLongAsItIsThere() async throws {
        try scratch.tool("codex", "")
        let mine = try scratch.put("", at: "mine/my-codex", mode: 0o755)
        let finder = try finder()
        await finder.choose(mine, for: .codex)
        #expect(await finder.find(.codex)?.url.path == mine.path)
        try FileManager.default.removeItem(at: mine)
        #expect(await finder.find(.codex)?.url.path == scratch.url("bin/codex").path)
    }

    @Test func takesPathsFromBetweenOtherOutput() {
        let answer = ShellAnswer("""
        Last login: yesterday
        /opt/homebrew/bin/codex
        claude: aliased to /Users/sam/.claude/local/claude
        /opt/homebrew/bin/unrelated
        PATH=/opt/homebrew/bin:relative:/usr/bin
        """)
        #expect(answer.tools == [.codex: URL(fileURLWithPath: "/opt/homebrew/bin/codex")])
        #expect(answer.folders.map(\.path) == ["/opt/homebrew/bin", "/usr/bin"])
    }

    @Test func newestNodeComesFirst() throws {
        for version in ["v9.11.2", "v22.3.0", "v20.10.0"] { try scratch.put("", at: ".nvm/versions/node/\(version)/bin/node") }
        let versions = UsualPlaces.toolFolders(home: scratch.home).map(\.path).filter { $0.contains(".nvm") }
        #expect(versions.map { $0.split(separator: "/").suffix(2).first } == ["v22.3.0", "v20.10.0", "v9.11.2"])
    }

    @Test func signsInWithTheToolsOwnCommand() async throws {
        // A name with a quote in it, to see that nothing in a path is taken for shell.
        let tool = try scratch.put("#!/bin/sh\necho \"$@\"\n", at: "it's here/claude", mode: 0o755)
        let installed = InstalledTool(url: tool, folders: [], environment: scratch.environment)
        let file = try scratch.put(SignIn.script(.claude, installed), at: "Sign in.command", mode: 0o700)
        let answer = try await ToolRun.answer(of: file, [], environment: scratch.environment, within: .seconds(60))
        #expect(String(decoding: answer.output, as: UTF8.self) == "auth login\n")
        #expect(!scratch.exists("Sign in.command"))
    }
}
