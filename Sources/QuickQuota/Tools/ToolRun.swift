import Foundation

/// A command line tool while it runs.
///
/// Both of its outputs are read from the first moment, so it cannot get stuck on a full pipe. It always
/// comes to an end: when its time is over it is asked to leave, and a while later it is made to.
actor ToolRun {
    nonisolated let output: ToolOutput
    nonisolated let errors: ToolOutput
    private(set) var ranOutOfTime = false

    private let process = Process()
    private let input: FileHandle?
    private let exitStatus: Task<Int32, Never>
    private var clock: Task<Void, Never>?

    /// - Parameter talks: keeps the tool's input open for `send`. Otherwise it is empty.
    init(_ tool: URL, _ arguments: [String], environment: [String: String], talks: Bool = false) throws {
        // Writing to a tool that has just quit would otherwise end the whole app.
        signal(SIGPIPE, SIG_IGN)
        let (input, output, errors) = (Pipe(), Pipe(), Pipe())
        process.executableURL = tool
        process.arguments = arguments
        process.environment = environment
        // Not the folder the app happens to be in: some tools read settings from where they start.
        process.currentDirectoryURL = FileManager.default.temporaryDirectory
        process.standardInput = talks ? input : FileHandle.nullDevice
        process.standardOutput = output
        process.standardError = errors
        let (exits, exit) = AsyncStream.makeStream(of: Int32.self)
        process.terminationHandler = { process in
            exit.yield(process.terminationStatus)
            exit.finish()
        }
        try process.run()

        self.input = talks ? input.fileHandleForWriting : nil
        self.output = ToolOutput(output.fileHandleForReading)
        self.errors = ToolOutput(errors.fileHandleForReading)
        exitStatus = Task { await exits.first { _ in true } ?? -1 }
    }

    /// Writes one line. A tool that is no longer listening shows by the end of its output.
    func send(_ line: String) {
        try? input?.write(contentsOf: Data("\(line)\n".utf8))
    }

    /// Gives the tool this long from now. A later call replaces an earlier one.
    func leave(after time: Duration, grace: Duration = .seconds(5)) {
        clock?.cancel()
        clock = Task {
            guard (try? await Task.sleep(for: time)) != nil else { return }
            ranOutOfTime = true
            process.terminate()
            guard (try? await Task.sleep(for: grace)) != nil, process.isRunning else { return }
            // Process gives every tool a group of its own, so this reaches what the tool has started too.
            kill(-process.processIdentifier, SIGKILL)
        }
    }

    /// Closes the tool's input, which tells it to finish, and waits until it has. Returns its exit status.
    @discardableResult
    func end(within time: Duration, grace: Duration = .seconds(5)) async -> Int32 {
        try? input?.close()
        leave(after: time, grace: grace)
        let status = await exitStatus.value
        clock?.cancel()
        // Something the tool left running may hold its outputs open for ever.
        Task { [output, errors] in
            try? await Task.sleep(for: .seconds(2))
            output.stop()
            errors.stop()
        }
        return status
    }
}

/// How a tool ended, and everything it said.
struct ToolAnswer: Sendable {
    let status: Int32
    let output: Data
    let errors: Data
    let ranOutOfTime: Bool
}

extension ToolRun {
    /// Starts a tool that needs no input, and waits for all it has to say.
    static func answer(
        of tool: URL, _ arguments: [String], environment: [String: String], within time: Duration, grace: Duration = .seconds(5)
    ) async throws -> ToolAnswer {
        let run = try ToolRun(tool, arguments, environment: environment)
        async let output = run.output.all()
        async let errors = run.errors.all()
        let status = await run.end(within: time, grace: grace)
        return await ToolAnswer(status: status, output: output, errors: errors, ranOutOfTime: run.ranOutOfTime)
    }
}
