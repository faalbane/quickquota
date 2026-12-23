import Foundation
import Testing
@testable import QuickQuota

struct JSONTextTests {
    @Test(arguments: [
        "", "{", "{}}", "{} x", #"{"a":1,}"#, #"{"a":[1,]}"#, #"{"a":1} // note"#, #"{/* note */}"#, "{'a':1}", #"{"a" 1}"#, #"{"a":}"#,
        #"{"a":01}"#, #"{"a":nope}"#, #"{"a":"unfinished}"#, "\u{FEFF}{}", String(repeating: "[", count: 5000),
    ])
    func onlyRealJSONIsAccepted(text: String) {
        #expect(JSONText(text) == nil)
    }

    @Test func findsMembersWhateverIsInThem() throws {
        let text = #" { "a\"}" : [1, {"b": "]"}], "ключ":"\\", "c" : {} , "n":-1.5e3} "#
        let json = try #require(JSONText(text))
        let members = try #require(json.members(of: json.whole))
        #expect(members.map(\.key) == [#"a"}"#, "ключ", "c", "n"])
        #expect(members.map { json.text($0.value) } == [#"[1, {"b": "]"}]"#, #""\\""#, "{}", "-1.5e3"])
        #expect(json.string(members[1].value) == #"\"#)
        #expect(json.string(members[3].value) == nil)
    }

    @Test func theLastOfTwoEqualKeysCounts() throws {
        let json = try #require(JSONText(#"{"a":1,"a":2}"#))
        #expect(json.member("a", of: json.whole).map { json.text($0.value) } == "2")
    }

    @Test(arguments: [
        ("{}", "{\n  \"x\": {\n    \"y\": \"z\"\n  }\n}"),
        ("{\n    \"a\": 1\n}\n", "{\n    \"a\": 1,\n    \"x\": {\n        \"y\": \"z\"\n    }\n}\n"),
        ("{\n\t\"a\": 1\n}", "{\n\t\"a\": 1,\n\t\"x\": {\n\t\t\"y\": \"z\"\n\t}\n}"),
        ("{\r\n  \"a\": 1\r\n}", "{\r\n  \"a\": 1,\r\n  \"x\": {\r\n    \"y\": \"z\"\r\n  }\r\n}"),
        (#"{"a":1}"#, #"{"a":1, "x": {"y": "z"}}"#),
    ])
    func addingFollowsTheLayoutAndRemovingUndoesIt(before: String, after: String) throws {
        var json = try #require(JSONText(before))
        json.append("x", ["y": "z"])
        #expect(json == JSONText(after))
        json.remove("x")
        #expect(json == JSONText(before))
    }

    @Test(arguments: [
        ("a", "{\n  \"b\": 2,\n  \"c\": 3\n}"),
        ("b", "{\n  \"a\": 1,\n  \"c\": 3\n}"),
        ("c", "{\n  \"a\": 1,\n  \"b\": 2\n}"),
        ("d", "{\n  \"a\": 1,\n  \"b\": 2,\n  \"c\": 3\n}"),
    ])
    func removingLeavesTheOthersAsTheyWere(key: String, after: String) throws {
        var json = try #require(JSONText("{\n  \"a\": 1,\n  \"b\": 2,\n  \"c\": 3\n}"))
        json.remove(key)
        #expect(json == JSONText(after))
    }

    @Test func slashesStayReadable() {
        #expect(JSONText.quoted(#"a/b "c" \"#) == #""a/b \"c\" \\""#)
    }
}

private extension JSONText {
    init?(_ text: String) { self.init(Data(text.utf8)) }
}
