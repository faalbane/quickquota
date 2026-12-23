import Foundation

/// Asks Codex itself, through `codex app-server`, the interface that its own apps use.
struct Codex: LimitSource {
    let tools: ToolFinder
    /// How long the whole conversation may take.
    var patience = 30

    func limits() async throws(Problem) -> Limits {
        guard let tool = await tools.find(.codex) else { throw .notInstalled }
        let run: ToolRun
        do {
            run = try ToolRun(tool.url, ["app-server"], environment: tool.environment, talks: true)
        } catch {
            throw .failed("Codex could not be started: \(error.localizedDescription)")
        }
        await run.leave(after: .seconds(patience))
        async let errors = run.errors.all()

        var conversation = CodexConversation(with: run)
        let ending = await conversation.askForLimits()
        await run.end(within: .seconds(5))

        switch ending {
        case .answer(let answer):
            return answer.limits(at: Date())
        case .problem(let problem):
            throw problem
        case .silence:
            if await run.ranOutOfTime { throw .failed("Codex did not answer within \(patience) seconds.") }
            let complaint = await ToolAnswer.complaint(in: errors)
            throw .failed("Codex quit before it answered." + (complaint.map { " It said: \($0)" } ?? ""))
        }
    }
}
