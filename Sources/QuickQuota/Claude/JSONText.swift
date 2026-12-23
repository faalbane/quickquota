import Foundation

/// JSON as the text that it is, for changing one value in somebody's file and leaving every other character
/// alone. An encoder would sort the keys, change the indentation and escape the slashes.
struct JSONText: Equatable, Sendable {
    struct Member: Equatable {
        let key: String
        /// From the opening quote of the key to the end of the value.
        let range: Range<Int>
        let value: Range<Int>
    }

    private(set) var bytes: [UInt8]

    /// Nil when this is anything but one complete JSON value.
    init?(_ data: Data) {
        // Foundation checks the words and numbers, but lets a comma too many pass. The scanner does not.
        guard (try? JSONSerialization.jsonObject(with: data, options: .fragmentsAllowed)) != nil else { return nil }
        bytes = Array(data)
        var scanner = JSONScanner(bytes: bytes)
        guard (try? scanner.document()) != nil else { return nil }
    }

    /// The value itself, without the white space around it.
    var whole: Range<Int> {
        var scanner = JSONScanner(bytes: bytes)
        return (try? scanner.document()) ?? 0..<0
    }

    /// The members of an object, or nil when the value is something else.
    func members(of object: Range<Int>) -> [Member]? {
        var scanner = JSONScanner(bytes: bytes, position: object.lowerBound)
        return try? scanner.members()
    }

    /// The last one counts when a key is there twice, as it does for the programs that read the file.
    func member(_ key: String, of object: Range<Int>) -> Member? {
        members(of: object)?.last { $0.key == key }
    }

    func text(_ range: Range<Int>) -> String { String(decoding: bytes[range], as: UTF8.self) }

    /// The string a value stands for, or nil when it is something else.
    func string(_ range: Range<Int>) -> String? { Self.unquoted(bytes[range]) }

    static func unquoted(_ bytes: ArraySlice<UInt8>) -> String? { try? JSONDecoder().decode(String.self, from: Data(bytes)) }

    static func quoted(_ text: String) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .withoutEscapingSlashes
        return (try? encoder.encode(text)).map { String(decoding: $0, as: UTF8.self) } ?? "\"\""
    }

    mutating func replace(_ range: Range<Int>, with text: String) {
        bytes.replaceSubrange(range, with: Array(text.utf8))
    }

    /// Adds an object of strings to the end of the outermost object, laid out like the members before it.
    mutating func append(_ key: String, _ fields: KeyValuePairs<String, String>) {
        let object = whole
        let members = members(of: object) ?? []
        let outer = members.first.map { lineStart(of: $0, in: object) } ?? "\n  "
        let inner = outer + outer.drop(while: \.isNewline)
        let comma = outer.isEmpty ? ", " : ","
        let value = fields.map { "\(Self.quoted($0)): \(Self.quoted($1))" }.joined(separator: comma + inner)
        let member = "\(Self.quoted(key)): {\(inner)\(value)\(outer)}"
        if let last = members.last {
            replace(last.range.upperBound..<last.range.upperBound, with: comma + outer + member)
        } else {
            replace(object, with: "{\(outer)\(member)\n}")
        }
    }

    /// The line break and the indentation before a member, or nothing when it is on the same line as the brace.
    private func lineStart(of member: Member, in object: Range<Int>) -> String {
        let gap = text(object.lowerBound + 1..<member.range.lowerBound)
        return gap.lastIndex(where: \.isNewline).map { String(gap[$0...]) } ?? ""
    }

    /// Takes a member out of the outermost object, with the comma that belonged to it.
    mutating func remove(_ key: String) {
        let object = whole
        guard let members = members(of: object), let index = members.lastIndex(where: { $0.key == key }) else { return }
        if index > 0 {
            replace(members[index - 1].range.upperBound..<members[index].range.upperBound, with: "")
        } else if members.count > 1 {
            replace(members[0].range.lowerBound..<members[1].range.lowerBound, with: "")
        } else {
            replace(object, with: "{}")
        }
    }
}
