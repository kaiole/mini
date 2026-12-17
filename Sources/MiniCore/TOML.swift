import Foundation

public struct TOMLError: Error, Equatable, CustomStringConvertible {
    public let line: Int
    public let message: String
    public var description: String { "line \(line): \(message)" }
}

public indirect enum TOMLValue: Equatable, Sendable {
    case string(String)
    case integer(Int64)
    case float(Double)
    case boolean(Bool)
    case datetime(String)
    case array([TOMLValue])
    case table(TOMLTable)
}

/// A table with its keys in file order and the line each was defined on.
public struct TOMLTable: Equatable, Sendable {
    public struct Entry: Equatable, Sendable {
        public let value: TOMLValue
        public let line: Int
    }

    public private(set) var keys: [String] = []
    private var entries: [String: Entry] = [:]
    public let line: Int

    init(line: Int) { self.line = line }

    public subscript(key: String) -> TOMLValue? { entries[key]?.value }
    public func line(of key: String) -> Int? { entries[key]?.line }

    mutating func append(_ key: String, _ value: TOMLValue, line: Int) {
        keys.append(key)
        entries[key] = Entry(value: value, line: line)
    }
}

/// A TOML 1.0 parser.
public enum TOML {
    public static func parse(_ text: String) throws(TOMLError) -> TOMLTable {
        var parser = Parser(text)
        return try parser.document()
    }
}

private final class Node {
    enum Origin { case implicit, header, dotted, inline }
    enum Child {
        case table(Node)
        case tables([Node])
        case value(TOMLValue, line: Int)
    }

    var origin: Origin
    let line: Int
    var order: [String] = []
    var children: [String: Child] = [:]

    init(_ origin: Origin, line: Int) {
        self.origin = origin
        self.line = line
    }

    func set(_ key: String, _ child: Child) {
        if children[key] == nil { order.append(key) }
        children[key] = child
    }

    func table() -> TOMLTable {
        var result = TOMLTable(line: line)
        for key in order {
            switch children[key]! {
            case .table(let node):
                result.append(key, .table(node.table()), line: node.line)
            case .tables(let nodes):
                result.append(key, .array(nodes.map { .table($0.table()) }), line: nodes[0].line)
            case .value(let value, let line):
                result.append(key, value, line: line)
            }
        }
        return result
    }
}

private enum Parsed {
    case value(TOMLValue)
    case inlineTable(Node)
}

private struct Parser {
    let s: [Unicode.Scalar]
    var i = 0
    var line = 1

    init(_ text: String) {
        s = Array(text.unicodeScalars)
        if s.first == "\u{FEFF}" { i = 1 }
    }

    var atEnd: Bool { i >= s.count }
    func peek(_ offset: Int = 0) -> Unicode.Scalar? { i + offset < s.count ? s[i + offset] : nil }

    func fail(_ message: String) -> TOMLError { TOMLError(line: line, message: message) }

    mutating func document() throws(TOMLError) -> TOMLTable {
        let root = Node(.header, line: 1)
        var current = root
        while true {
            skipWhitespace()
            guard let c = peek() else { break }
            if c == "#" {
                try skipComment()
            } else if isNewline() {
                try newline()
                continue
            } else if c == "[" {
                current = try header(root)
            } else {
                try keyValue(into: current, origin: .dotted)
            }
            try endOfLine()
        }
        return root.table()
    }

    // MARK: Lines and whitespace

    mutating func skipWhitespace() {
        while let c = peek(), c == " " || c == "\t" { i += 1 }
    }

    func isNewline() -> Bool {
        peek() == "\n" || (peek() == "\r" && peek(1) == "\n")
    }

    mutating func newline() throws(TOMLError) {
        if peek() == "\r" { i += 1 }
        guard peek() == "\n" else { throw fail("expected a newline") }
        i += 1
        line += 1
    }

    mutating func skipComment() throws(TOMLError) {
        i += 1
        while let c = peek(), !isNewline() {
            if isControl(c) && c != "\t" { throw fail("control character in comment") }
            i += 1
        }
    }

    mutating func endOfLine() throws(TOMLError) {
        skipWhitespace()
        if peek() == "#" { try skipComment() }
        if atEnd { return }
        guard isNewline() else { throw fail("expected the end of the line, found \"\(peek()!)\"") }
        try newline()
    }

    /// Whitespace, newlines and comments, as allowed between array elements.
    mutating func skipBlank() throws(TOMLError) {
        while true {
            skipWhitespace()
            if peek() == "#" { try skipComment() }
            if isNewline() { try newline() } else { return }
        }
    }

    // MARK: Keys and tables

    mutating func key() throws(TOMLError) -> [String] {
        var parts: [String] = []
        while true {
            skipWhitespace()
            parts.append(try simpleKey())
            skipWhitespace()
            if peek() == "." { i += 1 } else { return parts }
        }
    }

    mutating func simpleKey() throws(TOMLError) -> String {
        switch peek() {
        case "\"": return try basicString()
        case "'": return try literalString()
        default:
            var key = ""
            while let c = peek(), isBare(c) {
                key.unicodeScalars.append(c)
                i += 1
            }
            if key.isEmpty { throw fail("expected a key") }
            return key
        }
    }

    mutating func header(_ root: Node) throws(TOMLError) -> Node {
        let isArray = peek(1) == "["
        i += isArray ? 2 : 1
        let parts = try key()
        let name = parts.joined(separator: ".")
        guard peek() == "]", !isArray || peek(1) == "]" else {
            throw fail(isArray ? "expected \"]]\" after [[\(name)" : "expected \"]\" after [\(name)")
        }
        i += isArray ? 2 : 1

        var node = root
        for part in parts.dropLast() {
            switch node.children[part] {
            case nil:
                let child = Node(.implicit, line: line)
                node.set(part, .table(child))
                node = child
            case .table(let child):
                if child.origin == .inline { throw fail("cannot extend inline table \(part)") }
                node = child
            case .tables(let children):
                node = children[children.count - 1]
            case .value:
                throw fail("\(part) is not a table")
            }
        }
        let last = parts[parts.count - 1]
        let fresh = Node(.header, line: line)
        if isArray {
            switch node.children[last] {
            case nil: node.set(last, .tables([fresh]))
            case .tables(let children): node.set(last, .tables(children + [fresh]))
            default: throw fail("\(name) is already defined and is not an array of tables")
            }
            return fresh
        }
        switch node.children[last] {
        case nil:
            node.set(last, .table(fresh))
            return fresh
        case .table(let existing) where existing.origin == .implicit:
            existing.origin = .header
            return existing
        default:
            throw fail("table [\(name)] is defined twice")
        }
    }

    mutating func keyValue(into table: Node, origin: Node.Origin) throws(TOMLError) {
        let keyLine = line
        let parts = try key()
        guard peek() == "=" else { throw fail("expected \"=\" after \(parts.joined(separator: "."))") }
        i += 1
        skipWhitespace()
        let parsed = try value()

        var node = table
        for part in parts.dropLast() {
            switch node.children[part] {
            case nil:
                let child = Node(origin, line: keyLine)
                node.set(part, .table(child))
                node = child
            case .table(let child) where child.origin == origin || child.origin == .implicit:
                node = child
            default:
                throw TOMLError(line: keyLine, message: "\(part) is already defined")
            }
        }
        let last = parts[parts.count - 1]
        if node.children[last] != nil {
            throw TOMLError(line: keyLine, message: "\(parts.joined(separator: ".")) is defined twice")
        }
        switch parsed {
        case .value(let v): node.set(last, .value(v, line: keyLine))
        case .inlineTable(let inline): node.set(last, .table(inline))
        }
    }

    // MARK: Values

    mutating func value() throws(TOMLError) -> Parsed {
        guard let c = peek() else { throw fail("expected a value") }
        switch c {
        case "\"":
            if peek(1) == "\"" && peek(2) == "\"" { return .value(.string(try multilineString(literal: false))) }
            return .value(.string(try basicString()))
        case "'":
            if peek(1) == "'" && peek(2) == "'" { return .value(.string(try multilineString(literal: true))) }
            return .value(.string(try literalString()))
        case "[":
            return .value(try array())
        case "{":
            return .inlineTable(try inlineTable())
        default:
            return .value(try scalar())
        }
    }

    mutating func array() throws(TOMLError) -> TOMLValue {
        i += 1
        var elements: [TOMLValue] = []
        while true {
            try skipBlank()
            if peek() == "]" { i += 1; return .array(elements) }
            switch try value() {
            case .value(let v): elements.append(v)
            case .inlineTable(let node): elements.append(.table(node.table()))
            }
            try skipBlank()
            switch peek() {
            case ",": i += 1
            case "]": i += 1; return .array(elements)
            default: throw fail("expected \",\" or \"]\" in array")
            }
        }
    }

    mutating func inlineTable() throws(TOMLError) -> Node {
        let node = Node(.inline, line: line)
        i += 1
        skipWhitespace()
        if peek() == "}" { i += 1; return node }
        while true {
            try keyValue(into: node, origin: .inline)
            skipWhitespace()
            switch peek() {
            case ",": i += 1
            case "}": i += 1; return node
            default: throw fail("expected \",\" or \"}\" in inline table")
            }
        }
    }

    mutating func scalar() throws(TOMLError) -> TOMLValue {
        var token = ""
        while let c = peek(), isBare(c) || "+.:".unicodeScalars.contains(c) {
            token.unicodeScalars.append(c)
            i += 1
            // A date and a time may be separated by a space.
            if token.wholeMatch(of: Patterns.date) != nil, peek() == " ",
               let a = peek(1), let b = peek(2), isDigit(a), isDigit(b), peek(3) == ":" {
                token.append(" ")
                i += 1
            }
        }
        if token.isEmpty { throw fail("expected a value") }
        switch token {
        case "true": return .boolean(true)
        case "false": return .boolean(false)
        case "inf", "+inf": return .float(.infinity)
        case "-inf": return .float(-.infinity)
        case "nan", "+nan", "-nan": return .float(.nan)
        default: break
        }
        if token.wholeMatch(of: Patterns.decimal) != nil {
            guard let n = Int64(token.replacingOccurrences(of: "_", with: "")) else {
                throw fail("integer \(token) is out of range")
            }
            return .integer(n)
        }
        if let match = token.wholeMatch(of: Patterns.radix) {
            let radix = switch match.output.1 { case "x": 16; case "o": 8; default: 2 }
            guard let n = Int64(match.output.2.replacingOccurrences(of: "_", with: ""), radix: radix) else {
                throw fail("integer \(token) is out of range")
            }
            return .integer(n)
        }
        if token.wholeMatch(of: Patterns.float) != nil, let d = Double(token.replacingOccurrences(of: "_", with: "")) {
            return .float(d)
        }
        if token.wholeMatch(of: Patterns.datetime) != nil || token.wholeMatch(of: Patterns.time) != nil {
            return .datetime(token)
        }
        throw fail("invalid value \(token)")
    }

    // MARK: Strings

    mutating func basicString() throws(TOMLError) -> String {
        i += 1
        var out = ""
        while true {
            guard let c = peek(), !isNewline() else { throw fail("unterminated string") }
            i += 1
            switch c {
            case "\"": return out
            case "\\": out.unicodeScalars.append(try escape())
            default:
                if isControl(c) && c != "\t" { throw fail("control character in string") }
                out.unicodeScalars.append(c)
            }
        }
    }

    mutating func literalString() throws(TOMLError) -> String {
        i += 1
        var out = ""
        while true {
            guard let c = peek(), !isNewline() else { throw fail("unterminated string") }
            i += 1
            if c == "'" { return out }
            if isControl(c) && c != "\t" { throw fail("control character in string") }
            out.unicodeScalars.append(c)
        }
    }

    mutating func multilineString(literal: Bool) throws(TOMLError) -> String {
        let quote: Unicode.Scalar = literal ? "'" : "\""
        i += 3
        if isNewline() { try newline() }
        var out = ""
        while true {
            guard let c = peek() else { throw fail("unterminated multi-line string") }
            if c == quote && peek(1) == quote && peek(2) == quote {
                var count = 3
                while peek(count) == quote { count += 1 }
                if count > 5 { throw fail("too many quotes closing a multi-line string") }
                for _ in 0..<(count - 3) { out.unicodeScalars.append(quote) }
                i += count
                return out
            }
            if isNewline() {
                try newline()
                out.append("\n")
                continue
            }
            i += 1
            if c == "\\" && !literal {
                var j = i
                while j < s.count, s[j] == " " || s[j] == "\t" { j += 1 }
                if j < s.count, s[j] == "\n" || (s[j] == "\r" && j + 1 < s.count && s[j + 1] == "\n") {
                    i = j
                    while true {
                        skipWhitespace()
                        if isNewline() { try newline() } else { break }
                    }
                } else {
                    out.unicodeScalars.append(try escape())
                }
                continue
            }
            if isControl(c) && c != "\t" { throw fail("control character in string") }
            out.unicodeScalars.append(c)
        }
    }

    mutating func escape() throws(TOMLError) -> Unicode.Scalar {
        guard let c = peek() else { throw fail("unterminated string") }
        i += 1
        switch c {
        case "b": return "\u{08}"
        case "t": return "\t"
        case "n": return "\n"
        case "f": return "\u{0C}"
        case "r": return "\r"
        case "e": return "\u{1B}"
        case "\"": return "\""
        case "\\": return "\\"
        case "u", "U":
            let length = c == "u" ? 4 : 8
            var hex = ""
            for _ in 0..<length {
                guard let h = peek(), h.properties.isASCIIHexDigit else { throw fail("invalid unicode escape") }
                hex.unicodeScalars.append(h)
                i += 1
            }
            guard let code = UInt32(hex, radix: 16), let scalar = Unicode.Scalar(code) else {
                throw fail("invalid unicode escape \\\(c)\(hex)")
            }
            return scalar
        default:
            throw fail("invalid escape \\\(c)")
        }
    }

    // MARK: Characters

    func isBare(_ c: Unicode.Scalar) -> Bool {
        ("a"..."z").contains(c) || ("A"..."Z").contains(c) || isDigit(c) || c == "_" || c == "-"
    }

    func isDigit(_ c: Unicode.Scalar) -> Bool { ("0"..."9").contains(c) }

    func isControl(_ c: Unicode.Scalar) -> Bool { c.value < 0x20 || c.value == 0x7F }
}

private enum Patterns {
    nonisolated(unsafe) static let decimal = /[+-]?(0|[1-9](_?[0-9])*)/
    nonisolated(unsafe) static let radix = /0([xob])([0-9A-Fa-f](_?[0-9A-Fa-f])*)/
    nonisolated(unsafe) static let float = /[+-]?(0|[1-9](_?[0-9])*)(\.[0-9](_?[0-9])*)?([eE][+-]?[0-9](_?[0-9])*)?/
    nonisolated(unsafe) static let date = /[0-9]{4}-[0-9]{2}-[0-9]{2}/
    nonisolated(unsafe) static let datetime = /[0-9]{4}-[0-9]{2}-[0-9]{2}([Tt ][0-9]{2}:[0-9]{2}(:[0-9]{2}(\.[0-9]+)?)?([Zz]|[+-][0-9]{2}:[0-9]{2})?)?/
    nonisolated(unsafe) static let time = /[0-9]{2}:[0-9]{2}(:[0-9]{2}(\.[0-9]+)?)?/
}
