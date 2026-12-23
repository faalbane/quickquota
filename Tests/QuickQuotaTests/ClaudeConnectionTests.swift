import Foundation
import Testing
@testable import QuickQuota

/// All of this happens in a temporary home folder with made-up settings.
struct ClaudeConnectionTests {
    private static let settings = ".claude/settings.json"
    private static let support = "Library/Application Support/QuickQuota"
    private static let script = "\(support)/claude-status-line.sh"
    /// What goes around somebody's own command, as it stands in the file.
    private static let front = #"{ \"$HOME/Library/Application Support/QuickQuota/claude-status-line.sh\" --pass-on || cat; } | { "#
    private static let back = #"\n\n}"#

    private let scratch: Scratch
    private let connection: ClaudeConnection

    /// Somebody's settings, in an order and a style that no encoder would write.
    private static let custom = #"""
    {
        "theme" : "dark",
      "env": { "URL": "https:\/\/example.com/a", "EMPTY": "" },
        "statusLine": {
            "padding": 2,
            "command": "~\/bin/my line.sh --short \"$USER\"",
            "type": "command"
        },
        "unknownKey": [1,2 , 3.50],   "name": "Zoë \u00eb"
    }

    """#

    init() throws {
        scratch = try Scratch()
        connection = ClaudeConnection(files: ClaudeFiles(home: scratch.home), app: scratch.url("bin/QuickQuota"))
    }

    private var command: String? {
        get throws { try ClaudeSettings(Data(scratch.text(Self.settings).utf8))?.command }
    }

    @Test func withoutAFileOneIsMadeWithOnlyThisKeyAndOnlyForThePerson() throws {
        #expect(connection.state == .notConnected)
        try connection.connect()
        #expect(connection.state == .connected)
        #expect(try scratch.text(Self.settings) == #"""
        {
          "statusLine": {
            "type": "command",
            "command": "\"$HOME/Library/Application Support/QuickQuota/claude-status-line.sh\""
          }
        }

        """#)
        #expect(try scratch.mode(of: Self.settings) == 0o600)
        #expect(try scratch.mode(of: ".claude") == 0o700)

        try connection.disconnect()
        #expect(connection.state == .notConnected)
        #expect(try scratch.text(Self.settings) == "{}\n")
        #expect(try FileManager.default.contentsOfDirectory(atPath: scratch.url(Self.support).path).isEmpty)
    }

    @Test func onlyTheCommandChangesAndComesBackExactly() throws {
        try scratch.put(Self.custom, at: Self.settings, mode: 0o640)
        try connection.connect()
        let own = #"~\/bin/my line.sh --short \"$USER\""#
        #expect(try scratch.text(Self.settings) == Self.custom.replacing(own, with: Self.front + own + Self.back))
        #expect(try scratch.mode(of: Self.settings) == 0o640)

        try connection.disconnect()
        #expect(try scratch.text(Self.settings) == Self.custom)
        #expect(try scratch.mode(of: Self.settings) == 0o640)
        #expect(try FileManager.default.contentsOfDirectory(atPath: scratch.url(".claude").path) == ["settings.json"])
    }

    @Test func otherKeysStayAsTheyAreWhenThereWasNoStatusLine() throws {
        let before = "{\n\t\"b\": \"x\\/y\",\n\t\"a\": {\"statusLine\": 1}\n}"
        try scratch.put(before, at: Self.settings, mode: 0o600)
        try connection.connect()
        #expect(try scratch.text(Self.settings).hasPrefix("{\n\t\"b\": \"x\\/y\",\n\t\"a\": {\"statusLine\": 1},\n\t\"statusLine\": {\n\t\t\"type\""))
        try connection.disconnect()
        #expect(try scratch.text(Self.settings) == before)
    }

    @Test(arguments: ["null", "{}", "7", #"{"type": "command", "command": " "}"#, #"{"type": "command", "command": 7}"#])
    func aStatusLineThatIsNotACommandIsLeftAlone(value: String) throws {
        let before = "{\"statusLine\": \(value), \"a\": 1}"
        try scratch.put(before, at: Self.settings)
        #expect(throws: ClaudeConnection.Refusal.notACommand) { try connection.connect() }
        #expect(try scratch.text(Self.settings) == before)
        #expect(connection.state == .notConnected)
        #expect(!scratch.exists(Self.support))
    }

    @Test(arguments: ["", "{", "// mine\n{}", #"{"a": 1,}"#, "[]", "\"text\""])
    func aFileThatIsNotValidIsNotTouched(text: String) throws {
        try scratch.put(text, at: Self.settings)
        let sentence = "Claude Code's settings file is not valid JSON, so QuickQuota does not touch it. Correct ~/.claude/settings.json and try again."
        #expect(connection.state == .unreadable(sentence))
        #expect { try connection.connect() } throws: { $0.localizedDescription == sentence }
        #expect(try scratch.text(Self.settings) == text)
        #expect(!scratch.exists(Self.support))
    }

    @Test func aSymbolicLinkStaysOne() throws {
        try scratch.put(Self.custom, at: "dotfiles/claude.json", mode: 0o600)
        try FileManager.default.createDirectory(at: scratch.url(".claude"), withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(atPath: scratch.url(Self.settings).path, withDestinationPath: "../dotfiles/claude.json")
        try connection.connect()
        #expect(connection.state == .connected)
        #expect(try FileManager.default.destinationOfSymbolicLink(atPath: scratch.url(Self.settings).path) == "../dotfiles/claude.json")
        #expect(try scratch.text("dotfiles/claude.json").contains("claude-status-line.sh"))
        #expect(try scratch.mode(of: "dotfiles/claude.json") == 0o600)
        #expect(try FileManager.default.contentsOfDirectory(atPath: scratch.url("dotfiles").path) == ["claude.json"])
        try connection.disconnect()
        #expect(try scratch.text("dotfiles/claude.json") == Self.custom)
    }

    @Test func aLinkToNowhereIsLeftAlone() throws {
        try FileManager.default.createDirectory(at: scratch.url(".claude"), withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(atPath: scratch.url(Self.settings).path, withDestinationPath: "gone.json")
        #expect(throws: ClaudeConnection.Refusal.brokenLink) { try connection.connect() }
        #expect(try FileManager.default.destinationOfSymbolicLink(atPath: scratch.url(Self.settings).path) == "gone.json")
    }

    @Test func aReadOnlyFileIsLeftAlone() throws {
        try scratch.put(Self.custom, at: Self.settings, mode: 0o444)
        #expect(throws: ClaudeConnection.Refusal.readOnly) { try connection.connect() }
        #expect(try scratch.text(Self.settings) == Self.custom)
        #expect(connection.state == .notConnected, "nothing is left of the attempt")
    }

    @Test func whatSomebodyElseWritesAtTheSameTimeIsKept() throws {
        try scratch.put(Self.custom, at: Self.settings)
        var connection = connection
        connection.beforeReplacing = { [scratch] in
            try scratch.put(scratch.text(Self.settings).replacing("\"dark\"", with: "\"light\""), at: Self.settings)
        }
        try connection.connect()
        #expect(connection.state == .connected)
        #expect(try scratch.text(Self.settings).contains("\"light\""))

        connection.beforeReplacing = { [scratch] in
            try scratch.put(scratch.text(Self.settings).replacing("\"light\"", with: "\"dark\""), at: Self.settings)
        }
        try connection.disconnect()
        #expect(try scratch.text(Self.settings) == Self.custom)
    }

    @Test func aFileThatAppearsAtTheSameTimeIsKept() throws {
        let theirs = #"{"theme": "dark"}"#
        var connection = connection
        connection.beforeReplacing = { [scratch] in try scratch.put(theirs, at: Self.settings) }
        try connection.connect()
        #expect(connection.state == .connected)
        #expect(try scratch.text(Self.settings).hasPrefix(#"{"theme": "dark", "statusLine""#))
        try self.connection.disconnect()
        #expect(try scratch.text(Self.settings) == theirs)
    }

    @Test func aFileThatKeepsChangingIsLeftAlone() throws {
        try scratch.put(Self.custom, at: Self.settings)
        var connection = connection
        connection.beforeReplacing = { [scratch] in try scratch.put(scratch.text(Self.settings) + "\n", at: Self.settings) }
        #expect(throws: ClaudeConnection.Refusal.keepsChanging) { try connection.connect() }
        #expect(try scratch.text(Self.settings) == Self.custom + "\n\n\n", "one for each attempt")
        #expect(try FileManager.default.contentsOfDirectory(atPath: scratch.url(".claude").path) == ["settings.json"])
        #expect(connection.state == .notConnected, "nothing is left of the attempts")
    }

    /// There can be keys in the settings.
    @Test func theNewFileIsPrivateUntilItIsInPlace() async throws {
        try scratch.put(Self.custom, at: Self.settings, mode: 0o644)
        try scratch.put("left over", at: ".claude/.settings.json.quickquota", mode: 0o644)
        try await confirmation { wasLookedAt in
            var connection = connection
            connection.beforeReplacing = { [scratch] in
                let mode = try scratch.mode(of: ".claude/.settings.json.quickquota")
                #expect(mode == 0o600)
                wasLookedAt()
            }
            try connection.connect()
        }
        #expect(try scratch.mode(of: Self.settings) == 0o644)
    }

    @Test @MainActor func settingsSaysWhatWentWrongOnceAndOnlyUntilItIsRight() throws {
        try scratch.put(Self.custom, at: Self.settings, mode: 0o444)
        let link = ClaudeLink(connection)
        link.connect()
        #expect(link.problem == ClaudeConnection.Refusal.readOnly.errorDescription)
        link.look()
        #expect(link.problem == nil)

        try FileManager.default.removeItem(at: scratch.url(Self.settings))
        try scratch.put("{", at: Self.settings)
        link.connect()
        #expect(link.state == connection.state)
        #expect(link.problem == nil, "the state says it already")
        try scratch.put("{}", at: Self.settings)
        link.connect()
        #expect(link.state == .connected)
    }

    @Test func connectingTwiceDoesNotLoseThePersonsOwn() throws {
        try scratch.put(Self.custom, at: Self.settings)
        try connection.connect()
        let settings = try scratch.text(Self.settings)
        try connection.connect()
        #expect(try scratch.text(Self.settings) == settings)
        try connection.disconnect()
        #expect(try scratch.text(Self.settings) == Self.custom)
    }

    @Test func aSettingThatWasChangedOrRemovedIsNoticed() throws {
        try scratch.put(Self.custom, at: Self.settings)
        try connection.connect()
        let changed = #"{"statusLine": {"type": "command", "command": "new.sh"}}"#
        try scratch.put(changed, at: Self.settings)
        #expect(connection.state == .undone)

        // Connecting again keeps the new one, not the one from before.
        try connection.connect()
        #expect(connection.state == .connected)
        try connection.disconnect()
        #expect(try scratch.text(Self.settings) == changed)

        try connection.connect()
        try scratch.put("{}", at: Self.settings)
        #expect(connection.state == .undone)
        try connection.disconnect()
        #expect(try scratch.text(Self.settings) == "{}", "it is not ours any more")
        #expect(connection.state == .notConnected)
    }

    @Test func whatChangesWhileConnectedIsKept() throws {
        try scratch.put(#"{"statusLine": {"type": "command", "command": "mine.sh"}, "a": 1}"#, at: Self.settings)
        try connection.connect()
        let text = try scratch.text(Self.settings)
        try scratch.put(text.replacing("\"a\": 1", with: "\"a\": 2").replacing("mine.sh", with: "mine.sh --new"), at: Self.settings)
        #expect(connection.state == .connected)
        try connection.disconnect()
        #expect(try scratch.text(Self.settings) == #"{"statusLine": {"type": "command", "command": "mine.sh --new"}, "a": 2}"#)
    }

    @Test func anotherProgramMayWriteTheFileInItsOwnStyle() throws {
        try scratch.put(Self.custom, at: Self.settings)
        try connection.connect()
        let object = try JSONSerialization.jsonObject(with: Data(scratch.text(Self.settings).utf8))
        let rewritten = try JSONSerialization.data(withJSONObject: object)
        try scratch.put(String(decoding: rewritten, as: UTF8.self), at: Self.settings)
        #expect(try scratch.text(Self.settings).contains(#"\/claude-status-line.sh"#), "this one escapes slashes")
        try connection.disconnect()
        #expect(try command == #"~/bin/my line.sh --short "$USER""#)
    }

    @Test func aChangeToOurPartIsNotGuessedAt() throws {
        try scratch.put(Self.custom, at: Self.settings)
        try connection.connect()
        let changed = try scratch.text(Self.settings).replacing("|| cat; ", with: "; ")
        try scratch.put(changed, at: Self.settings)
        #expect(throws: ClaudeConnection.Refusal.changedByHand) { try connection.disconnect() }
        #expect(try scratch.text(Self.settings) == changed)
        #expect(scratch.exists(Self.script), "the setting still leads there")
    }

    /// Some people keep their settings in a folder that all of their Macs share.
    @Test func anotherMacWithTheSameSettingsCanJoinAndLeave() throws {
        try scratch.put(Self.custom, at: Self.settings)
        try connection.connect()
        let other = try Scratch()
        try other.put(scratch.text(Self.settings), at: Self.settings)
        let theirs = ClaudeConnection(files: ClaudeFiles(home: other.home), app: other.url("Applications/QuickQuota"))
        try theirs.refreshScript()
        #expect(theirs.state == .connected)
        #expect(try other.text(Self.script).contains("Applications/QuickQuota"))
        try FileManager.default.removeItem(at: other.url(Self.support))
        try theirs.disconnect()
        #expect(try other.text(Self.settings) == Self.custom)
    }

    @Test func theScriptOfTheOldVersionIsReplacedAndNotKept() throws {
        let old = "/bin/sh \\\"\(scratch.home.path)/Library/Application Support/QuickQuota/claude-statusline-hook.sh\\\""
        try scratch.put("{\"statusLine\": {\"type\": \"command\", \"command\": \"\(old)\"}}", at: Self.settings)
        #expect(connection.state == .notConnected)
        try connection.connect()
        #expect(connection.state == .connected)
        #expect(try command?.contains("claude-statusline-hook") == false)
        try connection.disconnect()
        #expect(try command == nil)
    }

    @Test func theScriptFollowsTheAppWhenItIsMoved() throws {
        let moved = ClaudeConnection(files: connection.files, app: scratch.url("Applications/QuickQuota"))
        try moved.refreshScript()
        #expect(!scratch.exists(Self.support), "nothing to do before it is connected")
        try connection.connect()
        try moved.refreshScript()
        #expect(try scratch.text(Self.script).contains("Applications/QuickQuota"))
        #expect(try scratch.mode(of: Self.script) == 0o755)
        #expect(try FileManager.default.contentsOfDirectory(atPath: scratch.url(Self.support).path) == ["claude-status-line.sh"])
    }
}
