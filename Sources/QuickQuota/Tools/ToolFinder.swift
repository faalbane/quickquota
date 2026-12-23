import Foundation

/// Finds the command line tools on this Mac. An app that was opened from Finder does not know the PATH of
/// the person's shell, so it asks the shell once, and looks in the usual folders after that.
actor ToolFinder {
    private let usualFolders: @Sendable () -> [URL]
    private let shell: URL?
    private let shellTime: Duration
    private let environment: [String: String]
    private var chosen: [Tool: URL]
    private var shellAnswer: Task<ShellAnswer, Never>?

    /// - Parameters:
    ///   - usualFolders: best first. Asked for every time, because people install things.
    ///   - shellTime: how long the shell may take, which has the person's start-up files to go through.
    ///   - chosen: what the person picked in Settings. It wins as long as it is there.
    init(
        usualFolders: @escaping @Sendable () -> [URL], shell: URL?, shellTime: Duration = .seconds(5),
        environment: [String: String] = ProcessInfo.processInfo.environment, chosen: [Tool: URL] = [:]
    ) {
        self.usualFolders = usualFolders
        self.shell = shell
        self.shellTime = shellTime
        self.environment = environment
        self.chosen = chosen
    }

    func choose(_ url: URL?, for tool: Tool) { chosen[tool] = url }

    func find(_ tool: Tool) async -> InstalledTool? {
        let known = await askShell()
        let folders = known.folders + usualFolders()
        let places = [chosen[tool], known.tools[tool]].compactMap(\.self) + folders.map { $0.appendingPathComponent(tool.rawValue) }
        guard let url = places.first(where: Self.canRun) else { return nil }
        return InstalledTool(url: url, folders: folders, environment: environment)
    }

    private func askShell() async -> ShellAnswer {
        if let shellAnswer { return await shellAnswer.value }
        let asking = Task { [shell, shellTime, environment] in
            // Interactive shells ignore being asked to leave, so this one is not given long.
            guard let shell, let answer = try? await ToolRun.answer(
                of: shell, ["-ilc", ShellAnswer.question], environment: environment, within: shellTime, grace: .seconds(1)
            ) else { return ShellAnswer("") }
            return ShellAnswer(String(decoding: answer.output, as: UTF8.self))
        }
        shellAnswer = asking
        return await asking.value
    }

    private static func canRun(_ url: URL) -> Bool {
        var isFolder: ObjCBool = false
        return FileManager.default.fileExists(atPath: url.path, isDirectory: &isFolder) && !isFolder.boolValue
            && FileManager.default.isExecutableFile(atPath: url.path)
    }
}

/// Where the shell of the person would look, taken from between whatever else its start-up files print.
struct ShellAnswer: Equatable, Sendable {
    static let question = Tool.allCases.map { "command -v \($0.rawValue)" }.joined(separator: "; ") + "; echo \"PATH=$PATH\""

    private(set) var tools: [Tool: URL] = [:]
    private(set) var folders: [URL] = []

    init(_ text: String) {
        for line in text.split(whereSeparator: \.isNewline) {
            if line.hasPrefix("/") {
                let url = URL(fileURLWithPath: String(line))
                if let tool = Tool(rawValue: url.lastPathComponent) { tools[tool] = url }
            } else if line.hasPrefix("PATH=") {
                folders = line.dropFirst(5).split(separator: ":").filter { $0.hasPrefix("/") }.map { URL(fileURLWithPath: String($0)) }
            }
        }
    }
}
