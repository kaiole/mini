import Testing
@testable import MiniCore

@Suite struct TOMLTests {
    @Test func stringsOfEveryKind() throws {
        let unicodeEscape = "\\" + "u" + "00E9"
        let table = try TOML.parse(#"""
            basic = "tab\tquote\" UNICODE"
            literal = 'C:\path'
            multi = """
            one \
               two"""
            multiLiteral = '''
            raw\n'''
            """#.replacingOccurrences(of: "UNICODE", with: unicodeEscape))
        #expect(table["basic"] == .string("tab\tquote\" \u{E9}"))
        #expect(table["literal"] == .string(#"C:\path"#))
        #expect(table["multi"] == .string("one two"))
        #expect(table["multiLiteral"] == .string(#"raw\n"#))
    }

    @Test func numbersBooleansAndArrays() throws {
        let table = try TOML.parse("a = 1_000\nb = 0x10\nc = 6.5e-1\nd = true\ne = [1, [2, 3], ]\nf = inf")
        #expect(table["a"] == .integer(1000))
        #expect(table["b"] == .integer(16))
        #expect(table["c"] == .float(0.65))
        #expect(table["d"] == .boolean(true))
        #expect(table["e"] == .array([.integer(1), .array([.integer(2), .integer(3)])]))
        #expect(table["f"] == .float(.infinity))
    }

    @Test func tablesDottedKeysAndInlineTables() throws {
        let table = try TOML.parse("x.y = 1\n[a.b]\nc = { d = 2 }\n[[list]]\nn = 1\n[[list]]\nn = 2")
        guard case .table(let x)? = table["x"], case .table(let a)? = table["a"],
              case .table(let b)? = a["b"], case .table(let c)? = b["c"], case .array(let list)? = table["list"] else {
            Issue.record("wrong structure")
            return
        }
        #expect(x["y"] == .integer(1))
        #expect(c["d"] == .integer(2))
        #expect(list.count == 2)
    }

    @Test(arguments: [
        "a = 1\na = 2",
        "[t]\n[t]",
        "a = {b = 1}\n[a]",
        "a.b = 1\n[a.b]",
        "a = ",
        "a = \"unterminated",
        "a = 01",
        "a = -0x10",
        "= 1",
        "a = 1 b = 2",
        "a = [1,,2]",
        "a = {b = 1,}",
    ])
    func rejectsInvalidDocuments(_ text: String) {
        #expect(throws: TOMLError.self) { try TOML.parse(text) }
    }

    @Test func errorsNameTheirLine() {
        do {
            _ = try TOML.parse("a = 1\n\nb = ?")
            Issue.record("parsed")
        } catch {
            #expect(error.line == 3)
        }
    }
}
