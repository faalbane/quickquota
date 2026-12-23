import Foundation

/// Asks Antigravity's command line tool: `agy usage --json`.
struct Antigravity: LimitSource {
    let tools: ToolFinder

    func limits() async throws(Problem) -> Limits {
        guard let tool = await tools.find(.agy) else { throw .notInstalled }
        let usage = try await tool.answer("Antigravity", ["usage", "--json"])
        guard usage.status == 0 else {
            let isSignedOut = try await tool.answer("Antigravity", ["login", "--status"]).status == 1
            if isSignedOut { throw .signedOut }
            throw .failed("Antigravity said: \(ToolAnswer.complaint(in: usage.errors) ?? "error \(usage.status)")")
        }
        guard let answer = try? JSONDecoder.forAnswers.decode(AntigravityAnswer.self, from: usage.output) else {
            throw .failed("Antigravity answered in a way QuickQuota does not understand. A newer version of QuickQuota may help.")
        }
        return Limits(windows: answer.windows, facts: answer.facts, time: Date())
    }
}
