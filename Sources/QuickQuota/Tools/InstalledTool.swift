import Foundation

/// A tool that was found on this Mac, ready to be started.
struct InstalledTool: Equatable, Sendable {
    let url: URL
    let environment: [String: String]

    /// - Parameter folders: where the tool may find other tools it needs.
    init(url: URL, folders: [URL], environment: [String: String]) {
        self.url = url
        // Its own folder comes first: a tool that is a Node script then runs on the Node it was installed with.
        let path = [url.deletingLastPathComponent()] + folders
        self.environment = environment.merging(["PATH": path.map(\.path).joined(separator: ":")]) { $1 }
    }

    /// Starts the tool and waits for its answer. The name is for the sentence that says what went wrong.
    func answer(_ name: String, _ arguments: [String], within seconds: Int = 30) async throws(Problem) -> ToolAnswer {
        let answer: ToolAnswer
        do {
            answer = try await ToolRun.answer(of: url, arguments, environment: environment, within: .seconds(seconds))
        } catch {
            throw .failed("\(name) could not be started: \(error.localizedDescription)")
        }
        if answer.ranOutOfTime { throw .failed("\(name) did not answer within \(seconds) seconds.") }
        return answer
    }
}

extension ToolAnswer {
    /// The line in a tool's complaints that says the most.
    static func complaint(in errors: Data) -> String? {
        // The beginning is enough. A tool in trouble can write megabytes, and in colour.
        let lines = String(decoding: errors.prefix(10_000), as: UTF8.self)
            .replacing(/\u{1B}\[[0-9;]*+[A-Za-z]/, with: "")
            .split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        let best = lines.first { $0.localizedCaseInsensitiveContains("error") } ?? lines.first
        return best.map { String($0.prefix(200)) }
    }
}
