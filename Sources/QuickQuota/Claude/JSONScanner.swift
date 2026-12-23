/// Walks over JSON text and finds where its values begin and end.
struct JSONScanner {
    struct Invalid: Error {}

    /// Deeper than any settings file, and shallow enough for the stack.
    private static let deepest = 200

    let bytes: [UInt8]
    var position = 0

    /// The range of the only value in the text.
    mutating func document() throws -> Range<Int> {
        skipSpace()
        let range = try value(depth: 0)
        skipSpace()
        guard position == bytes.count else { throw Invalid() }
        return range
    }

    /// The members of the object that starts here.
    mutating func members(depth: Int = 0) throws -> [JSONText.Member] {
        var members: [JSONText.Member] = []
        try items(from: "{", to: "}") { scanner in
            let start = scanner.position
            let key = try scanner.string()
            scanner.skipSpace()
            guard scanner.take(":") else { throw Invalid() }
            scanner.skipSpace()
            let value = try scanner.value(depth: depth + 1)
            members.append(.init(key: key, range: start..<value.upperBound, value: value))
        }
        return members
    }

    private mutating func value(depth: Int) throws -> Range<Int> {
        guard depth < Self.deepest, position < bytes.count else { throw Invalid() }
        let start = position
        switch bytes[position] {
        case UInt8(ascii: "{"): _ = try members(depth: depth)
        case UInt8(ascii: "["): try items(from: "[", to: "]") { _ = try $0.value(depth: depth + 1) }
        case UInt8(ascii: "\""): _ = try string()
        default:
            while position < bytes.count, !Self.endsWord.contains(bytes[position]) { position += 1 }
            guard position > start else { throw Invalid() }
        }
        return start..<position
    }

    private static let space = Array(" \n\r\t".utf8)
    private static let endsWord = space + Array(",]}".utf8)

    private mutating func items(from open: Unicode.Scalar, to close: Unicode.Scalar, each: (inout JSONScanner) throws -> Void) throws {
        guard take(open) else { throw Invalid() }
        skipSpace()
        if take(close) { return }
        repeat {
            skipSpace()
            try each(&self)
            skipSpace()
        } while take(",")
        guard take(close) else { throw Invalid() }
    }

    private mutating func string() throws -> String {
        let start = position
        guard take("\"") else { throw Invalid() }
        while position < bytes.count, bytes[position] != UInt8(ascii: "\"") {
            position += bytes[position] == UInt8(ascii: "\\") ? 2 : 1
        }
        guard take("\"") else { throw Invalid() }
        return JSONText.unquoted(bytes[start..<position]) ?? ""
    }

    private mutating func take(_ character: Unicode.Scalar) -> Bool {
        guard position < bytes.count, bytes[position] == UInt8(ascii: character) else { return false }
        position += 1
        return true
    }

    private mutating func skipSpace() {
        while position < bytes.count, Self.space.contains(bytes[position]) { position += 1 }
    }
}
