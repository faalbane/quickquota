import Foundation

/// The few messages it takes to learn the limits, one JSON object per line in both directions. The app
/// server wants to be greeted first. It also reports things nobody asked for, which are skipped.
struct CodexConversation {
    enum Ending {
        case answer(CodexAnswer)
        case problem(Problem)
        /// Codex quit, or was stopped, in the middle of it.
        case silence
    }

    private enum Reply<Value> {
        case value(Value)
        case refusal(String)
        case silence
    }

    private let run: ToolRun
    private var lines: AsyncStream<Data>.Iterator
    private var lastID = 0

    init(with run: ToolRun) {
        self.run = run
        lines = run.output.lines.makeAsyncIterator()
    }

    mutating func askForLimits() async -> Ending {
        let greeting = #"{"clientInfo":{"name":"quickquota","title":"QuickQuota","version":"\#(NextUp.version)"}}"#
        switch await ask("initialize", greeting, for: Anything.self) {
        case .value: await run.send(#"{"method":"initialized"}"#)
        case .refusal(let reason): return .problem(.failed("Codex said: \(reason)"))
        case .silence: return .silence
        }
        switch await ask("account/rateLimits/read", for: CodexAnswer.self) {
        case .value(let answer): return .answer(answer)
        case .refusal(let reason): return await explain(reason)
        case .silence: return .silence
        }
    }

    /// Codex refuses in the same way whether nobody is signed in or something else is wrong, so ask who is there.
    private mutating func explain(_ reason: String) async -> Ending {
        switch await ask("account/read", #"{"refreshToken":false}"#, for: CodexAccount.self) {
        case .value(let answer): .problem(answer.problem ?? .failed("Codex said: \(reason)"))
        case .refusal: .problem(.failed("Codex said: \(reason)"))
        case .silence: .silence
        }
    }

    private mutating func ask<Value: Decodable>(_ method: String, _ params: String? = nil, for: Value.Type) async -> Reply<Value> {
        lastID += 1
        let extra = params.map { #","params":\#($0)"# } ?? ""
        await run.send(#"{"id":\#(lastID),"method":"\#(method)"\#(extra)}"#)
        while let line = await lines.next() {
            guard let message = try? JSONDecoder.forAnswers.decode(Message.self, from: line), message.id == lastID, message.method == nil else { continue }
            if let error = message.error { return .refusal(error.message) }
            guard let answer = try? JSONDecoder.forAnswers.decode(Answer<Value>.self, from: line) else {
                return .refusal("something QuickQuota does not understand. A newer version of QuickQuota may help.")
            }
            return .value(answer.result)
        }
        return .silence
    }

    private struct Message: Decodable {
        struct Failure: Decodable { let message: String }
        let id: Int?
        let method: String?
        let error: Failure?
    }

    private struct Answer<Value: Decodable>: Decodable { let result: Value }

    private struct Anything: Decodable {}
}
