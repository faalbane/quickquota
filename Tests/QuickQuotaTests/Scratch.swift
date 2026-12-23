import Foundation
@testable import QuickQuota

/// A home folder that goes away with the test, with tools in it that are only a few lines of shell.
final class Scratch: Sendable {
    let home: URL

    init() throws {
        home = FileManager.default.temporaryDirectory.appendingPathComponent("QuickQuotaTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
    }

    deinit { try? FileManager.default.removeItem(at: home) }

    func url(_ path: String) -> URL { home.appendingPathComponent(path) }

    @discardableResult
    func put(_ text: String, at path: String, mode: Int = 0o644) throws -> URL {
        let file = url(path)
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: file)
        try FileManager.default.setAttributes([.posixPermissions: mode], ofItemAtPath: file.path)
        return file
    }

    func text(_ path: String) throws -> String { try String(contentsOf: url(path), encoding: .utf8) }

    func exists(_ path: String) -> Bool { FileManager.default.fileExists(atPath: url(path).path) }

    func mode(of path: String) throws -> Int {
        try FileManager.default.attributesOfItem(atPath: url(path).path)[.posixPermissions] as? Int ?? 0
    }

    @discardableResult
    func tool(_ name: String, _ script: String) throws -> URL {
        try put("#!/bin/sh\n\(script)\n", at: "bin/\(name)", mode: 0o755)
    }

    /// Finds only the tools of this test, and what every Mac has.
    var finder: ToolFinder {
        let folders = [url("bin"), URL(fileURLWithPath: "/usr/bin"), URL(fileURLWithPath: "/bin")]
        return ToolFinder(usualFolders: { folders }, shell: nil, environment: environment)
    }

    var environment: [String: String] { ["HOME": home.path, "PATH": "/usr/bin:/bin"] }

    /// Runs a line of shell the way other programs do, with this home folder.
    func shell(_ line: String, _ arguments: String...) async throws -> ToolAnswer {
        try await ToolRun.answer(of: URL(fileURLWithPath: "/bin/sh"), ["-c", line, "sh"] + arguments, environment: environment, within: .seconds(60))
    }
}

/// Waits for something that happens by itself, but not for ever.
@MainActor
func eventually(_ isTrue: @MainActor () async throws -> Bool) async rethrows -> Bool {
    for _ in 0..<600 {
        if try await isTrue() { return true }
        try? await Task.sleep(for: .milliseconds(50))
    }
    return false
}

extension Date {
    /// 23 December 2026, 14:05 UTC, a Wednesday.
    static let noonish = Date(timeIntervalSince1970: 1_798_034_700)
}
