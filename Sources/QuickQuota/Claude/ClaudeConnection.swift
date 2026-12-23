import Foundation
import System

/// The connection to Claude Code's status line.
///
/// Claude Code hands its limits to the command in the `statusLine` setting. While connected, that command
/// begins with a short script of ours, which keeps the limits.
struct ClaudeConnection: Sendable {
    enum State: Equatable, Sendable {
        case connected
        case notConnected
        /// It was connected, and somebody has changed or removed the setting since.
        case undone
        case unreadable(String)
    }

    let files: ClaudeFiles
    /// This app, which the script hands the limits to.
    let app: URL
    /// For tests: the last moment at which somebody else can write the settings.
    var beforeReplacing: @Sendable () throws -> Void = {}

    var state: State {
        do {
            if try settings(in: readSettings()).leadsToScript { return .connected }
            // Disconnecting would have taken the script away.
            return hasScript ? .undone : .notConnected
        } catch {
            return .unreadable(error.localizedDescription)
        }
    }

    func connect() throws {
        let hadScript = hasScript
        do {
            try changeSettings { settings in
                if !settings.leadsToScript, !settings.addScript() { throw Refusal.notACommand }
                // The setting comes last, so that it never leads to a script that is not there.
                try writeScript()
            }
        } catch {
            // Nothing stays behind that was not there before.
            if !hadScript { try? removeOwnFiles() }
            throw error
        }
    }

    /// Takes the script out of the setting, unless somebody else has done that already.
    func disconnect() throws {
        try changeSettings { settings in
            if settings.leadsToScript, !settings.removeScript() { throw Refusal.changedByHand }
        }
        try removeOwnFiles()
    }

    /// Brings the script up to date. The app may have been moved since it was written.
    func refreshScript() throws {
        if state == .connected { try writeScript() }
    }

    private var hasScript: Bool { FileManager.default.fileExists(atPath: files.script.path) }

    private func writeScript() throws {
        let text = ClaudeScript.text(app: app.path)
        guard (try? String(contentsOf: files.script, encoding: .utf8)) != text else { return }
        try FileManager.default.createDirectory(at: files.script.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: files.script, options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: files.script.path)
    }

    private func removeOwnFiles() throws {
        for file in [files.script, files.limits] where FileManager.default.fileExists(atPath: file.path) {
            try FileManager.default.removeItem(at: file)
        }
    }
}

/// Reading and writing the settings of Claude Code.
extension ClaudeConnection {
    enum Refusal: LocalizedError {
        case notJSON, readOnly, brokenLink, notACommand, changedByHand, keepsChanging

        var errorDescription: String? {
            switch self {
            case .notJSON: "Claude Code's settings file is not valid JSON, so QuickQuota does not touch it. Correct ~/.claude/settings.json and try again."
            case .readOnly: "Claude Code's settings file is read-only. Allow changes to ~/.claude/settings.json and try again."
            case .brokenLink: "~/.claude/settings.json is a link to a file that is not there. Put the file back and try again."
            case .notACommand: "The status line in ~/.claude/settings.json is not a command, so QuickQuota cannot join it. Remove it and try again."
            case .changedByHand: "Somebody has changed QuickQuota's part of the status line, so it is not touched. Take claude-status-line.sh out of ~/.claude/settings.json yourself."
            case .keepsChanging: "Something else keeps changing ~/.claude/settings.json, so QuickQuota has left it alone. Try again in a moment."
            }
        }
    }

    /// The file itself when `settings.json` is a symbolic link, so that people who keep their settings
    /// somewhere else still have the link afterwards.
    private var settingsFile: URL { files.settings.resolvingSymlinksInPath() }

    /// Nil when there is no file yet.
    private func readSettings() throws -> Data? {
        if FileManager.default.fileExists(atPath: settingsFile.path) { return try Data(contentsOf: settingsFile) }
        let isLink = (try? FileManager.default.destinationOfSymbolicLink(atPath: files.settings.path)) != nil
        if isLink { throw Refusal.brokenLink }
        return nil
    }

    private func settings(in text: Data?) throws -> ClaudeSettings {
        guard let text else { return .empty }
        guard let settings = ClaudeSettings(text) else { throw Refusal.notJSON }
        return settings
    }

    /// Claude Code writes the file as well. What it writes while we are at it must not get lost, so the change
    /// then starts over.
    private func changeSettings(_ change: (inout ClaudeSettings) throws -> Void) throws {
        for _ in 1...3 {
            let text = try readSettings()
            let old = try settings(in: text)
            var new = old
            try change(&new)
            if try new == old || replace(text, with: new.data) { return }
        }
        throw Refusal.keepsChanging
    }

    /// False when the file is no longer what was read.
    private func replace(_ old: Data?, with new: Data) throws -> Bool {
        let (manager, file) = (FileManager.default, settingsFile)
        let folder = file.deletingLastPathComponent()
        if old == nil {
            try manager.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        } else if !manager.isWritableFile(atPath: file.path) {
            throw Refusal.readOnly
        }
        let draft = folder.appendingPathComponent(".settings.json.quickquota")
        defer { try? manager.removeItem(at: draft) }
        try writePrivately(new, to: draft)
        try beforeReplacing()
        guard try readSettings() == old else { return false }
        if old == nil {
            try manager.moveItem(at: draft, to: file)
        } else {
            // In one step. The draft gets the permissions and other attributes of the file.
            _ = try manager.replaceItemAt(file, withItemAt: draft)
        }
        return true
    }

    /// There can be keys in the settings, so nobody else gets to read the new file, not even for a moment.
    private func writePrivately(_ data: Data, to file: URL) throws {
        // Still there if QuickQuota was stopped halfway the last time.
        try? FileManager.default.removeItem(at: file)
        let new = try FileDescriptor.open(
            FilePath(file.path), .writeOnly, options: [.create, .exclusiveCreate], permissions: .ownerReadWrite
        )
        _ = try new.closeAfter { try new.writeAll(data) }
    }
}
