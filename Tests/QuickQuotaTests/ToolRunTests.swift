import Foundation
import Testing
@testable import QuickQuota

struct ToolRunTests {
    private let scratch: Scratch

    init() throws { scratch = try Scratch() }

    private func answer(_ script: String) async throws -> ToolAnswer {
        try await ToolRun.answer(of: scratch.tool("tool", script), [], environment: scratch.environment, within: .seconds(60))
    }

    @Test func returnsWhatTheToolSaysAndHowItEnds() async throws {
        let answer = try await answer("echo out; echo err >&2; exit 3")
        #expect(String(decoding: answer.output, as: UTF8.self) == "out\n")
        #expect(String(decoding: answer.errors, as: UTF8.self) == "err\n")
        #expect(answer.status == 3)
        #expect(!answer.ranOutOfTime)
    }

    @Test func moreThanAPipeHoldsOnBothOutputsIsNoProblem() async throws {
        let answer = try await answer("head -c 300000 /dev/zero; head -c 300000 /dev/zero >&2")
        #expect(answer.output.count == 300_000)
        #expect(answer.errors.count == 300_000)
    }

    @Test func aToolThatWaitsForInputGetsNone() async throws {
        #expect(try await answer("cat; echo end").output == Data("end\n".utf8))
    }

    /// Starts a tool that never ends by itself, and waits until it has decided what to do when asked to leave.
    private func hangingTool(whenAsked action: String) async throws -> ToolRun {
        let tool = try scratch.tool("tool", "trap '\(action)' TERM; echo ready; while :; do sleep 0.1; done")
        let run = try ToolRun(tool, [], environment: scratch.environment)
        #expect(await run.output.lines.first { _ in true } == Data("ready".utf8))
        return run
    }

    @Test func aToolThatHangsIsAskedToLeave() async throws {
        let run = try await hangingTool(whenAsked: "exit 7")
        #expect(await run.end(within: .zero, grace: .seconds(60)) == 7)
        #expect(await run.ranOutOfTime)
    }

    @Test func aToolThatDoesNotWantToLeaveIsMadeTo() async throws {
        let run = try await hangingTool(whenAsked: "")
        #expect(await run.end(within: .zero, grace: .milliseconds(200)) == SIGKILL)
        #expect(await run.ranOutOfTime)
    }

    @Test func somethingLeftRunningDoesNotHoldUpTheAnswer() async throws {
        let answer = try await answer("sleep 60 & echo $!")
        let left = try #require(Int32(String(decoding: answer.output, as: UTF8.self).trimmingCharacters(in: .newlines)))
        #expect(kill(left, SIGKILL) == 0, "it should still have been running")
    }

    @Test func writingToAToolThatHasQuitDoesNoHarm() async throws {
        let run = try ToolRun(URL(fileURLWithPath: "/usr/bin/true"), [], environment: [:], talks: true)
        _ = await run.output.all()
        for _ in 0..<3 { await run.send("anyone there?") }
        #expect(await run.end(within: .seconds(60)) == 0)
    }

    @Test func failingToStartLeavesNoFilesOpen() throws {
        func openFiles() throws -> Int { try FileManager.default.contentsOfDirectory(atPath: "/dev/fd").count }
        let before = try openFiles()
        for _ in 0..<200 {
            autoreleasepool { () -> Void in
                #expect(throws: (any Error).self) { try ToolRun(scratch.url("nothing here"), [], environment: [:], talks: true) }
            }
        }
        // Other tests run at the same time and open some too, but not six for each of these.
        #expect(try openFiles() - before < 200)
    }

    @Test func readsLinesHoweverTheyArrive() async throws {
        let tool = try scratch.tool("tool", "printf 'one\\ntw'; sleep 0.2; printf 'o\\n\\nlast'")
        let run = try ToolRun(tool, [], environment: scratch.environment)
        var lines: [String] = []
        for await line in run.output.lines { lines.append(String(decoding: line, as: UTF8.self)) }
        #expect(lines == ["one", "two", "", "last"])
    }

    @Test func aFloodOfShortLinesIsNoTrouble() async throws {
        let run = try ToolRun(scratch.tool("tool", "yes '' | head -n 200000"), [], environment: scratch.environment)
        var count = 0
        for await _ in run.output.lines { count += 1 }
        #expect(count == 200_000)
    }

    @Test func complaintIsTheLineThatSaysMost() {
        #expect(ToolAnswer.complaint(in: Data("\n\u{1B}[31mError: no network\u{1B}[0m\n  at x\n".utf8)) == "Error: no network")
        #expect(ToolAnswer.complaint(in: Data("node:internal/modules:12\n  throw\nError: Cannot find module\n".utf8)) == "Error: Cannot find module")
        #expect(ToolAnswer.complaint(in: Data("env: node: No such file\n".utf8)) == "env: node: No such file")
        #expect(ToolAnswer.complaint(in: Data("\n".utf8)) == nil)
        let flood = String(repeating: "\u{1B}[31mno\u{1B}[0m\n", count: 400_000)
        #expect(ToolAnswer.complaint(in: Data(flood.utf8)) == "no", "without going through all of it")
    }
}
