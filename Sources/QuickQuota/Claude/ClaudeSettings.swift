import Foundation

/// The `statusLine` setting in the text of Claude Code's settings file, and how QuickQuota gets into it.
///
/// The person's own command stays inside the setting. QuickQuota's script goes in front of it and passes on
/// all it gets. So there is no copy that could get lost, by deleting the script or by sharing the file with
/// another Mac: where the script is missing, `cat` passes everything on.
struct ClaudeSettings: Equatable, Sendable {
    static let empty = ClaudeSettings(Data("{}\n".utf8))!

    private static let key = "statusLine"
    /// `$HOME` instead of the path, for people who share their settings between Macs.
    private static let script = #""$HOME/Library/Application Support/QuickQuota/claude-status-line.sh""#
    private static let front = "{ \(script) \(ClaudeScript.passOn) || cat; } | { "
    /// After an empty line, in case the person's command ends with a comment or a backslash.
    private static let back = "\n\n}"

    private var json: JSONText

    /// Nil when this is not the text of one JSON object.
    init?(_ data: Data) {
        guard let json = JSONText(data), json.members(of: json.whole) != nil else { return nil }
        self.json = json
    }

    var data: Data { Data(json.bytes) }

    /// What Claude Code runs for its status line.
    var command: String? { commandValue.flatMap(json.string) }

    var leadsToScript: Bool { command?.contains("QuickQuota/claude-status-line.sh") == true }

    /// Puts the script in front of the person's command, or in its place when there is none.
    /// False when there is a status line that is not a command.
    mutating func addScript() -> Bool {
        guard let value = commandValue else {
            guard json.member(Self.key, of: json.whole) == nil else { return false }
            json.append(Self.key, ["type": "command", "command": Self.script])
            return true
        }
        // The script of the first QuickQuota is of no use to anyone, so it is not worth keeping.
        if command?.contains("QuickQuota/claude-statusline-hook.sh") == true {
            json.replace(value, with: JSONText.quoted(Self.script))
        } else {
            json.replace(value, with: "\(Self.opening)\(json.text(value).dropFirst().dropLast())\(Self.closing)")
        }
        return true
    }

    /// Undoes `addScript`. False when somebody has changed our part of the command since.
    mutating func removeScript() -> Bool {
        guard let value = commandValue, let command else { return false }
        if command == Self.script {
            json.remove(Self.key)
            return true
        }
        // As it stands in the file, or as we would write it, in case another program has written the file since.
        let texts = [json.text(value), JSONText.quoted(command)]
        guard let text = texts.first(where: { $0.hasPrefix(Self.opening) && $0.hasSuffix(Self.closing) }) else { return false }
        json.replace(value, with: "\"\(text.dropFirst(Self.opening.count).dropLast(Self.closing.count))\"")
        return true
    }

    /// The front and the back as they stand in the file, with the quotes around the whole command.
    private static let opening = String(JSONText.quoted(front).dropLast())
    private static let closing = String(JSONText.quoted(back).dropFirst())

    /// Where the command is in the text. An empty one does not count.
    private var commandValue: Range<Int>? {
        guard let setting = json.member(Self.key, of: json.whole), let command = json.member("command", of: setting.value) else { return nil }
        return json.string(command.value)?.contains { !$0.isWhitespace } == true ? command.value : nil
    }
}
