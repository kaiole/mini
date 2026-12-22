import Foundation

/// How strongly a query matches a result, best first.
public enum MatchRank: Int, Comparable, Sendable {
    case shortcutExact = 1
    case nameExact
    case synonymExact
    case prefix
    case laterWordPrefix
    case synonymPrefix
    case initials
    case contiguous
    case inOrder

    public static func < (a: MatchRank, b: MatchRank) -> Bool { a.rawValue < b.rawValue }
}

/// A destination or command as search sees it.
public struct SearchItem: Sendable {
    public let id: String
    public let title: String
    let names: [MatchText]
    let shortcuts: [MatchText]
    let synonyms: [String]
    /// Matches only a query that is exactly one of its shortcuts.
    let exactShortcutOnly: Bool

    /// names are matched and ranked as the result's name; shortcuts are aliases and folder keys.
    public init(id: String, title: String, names: [String], shortcuts: [String] = [],
                synonyms: [String] = [], exactShortcutOnly: Bool = false) {
        self.id = id
        self.title = title
        self.names = names.map(MatchText.init)
        self.shortcuts = shortcuts.map(MatchText.init)
        self.synonyms = synonyms.map(Search.normalize)
        self.exactShortcutOnly = exactShortcutOnly
    }
}

struct MatchText: Sendable {
    let text: String
    /// Where each word after the first begins.
    let laterWords: [String.Index]
    let initials: String

    init(_ raw: String) {
        let text = Search.normalize(raw)
        self.text = text
        var starts: [String.Index] = []
        var previousIsWord = false
        for index in text.indices {
            let isWord = text[index].isLetter || text[index].isNumber
            if isWord && !previousIsWord { starts.append(index) }
            previousIsWord = isWord
        }
        initials = String(starts.map { text[$0] })
        laterWords = starts.first == text.startIndex ? Array(starts.dropFirst()) : starts
    }
}

/// What preference learning has recorded.
public struct Learned: Codable, Equatable, Sendable {
    /// The destination last chosen for each normalized query.
    public var lastSelection: [String: String] = [:]
    /// How many times each destination has been chosen.
    public var selections: [String: Int] = [:]

    enum CodingKeys: String, CodingKey {
        case lastSelection = "last_selection"
        case selections
    }

    public init() {}

    public mutating func record(query: String, id: String) {
        let q = Search.normalize(query)
        guard !q.isEmpty else { return }
        lastSelection[q] = id
        selections[id, default: 0] += 1
    }
}

public enum Search {
    public static func normalize(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    /// The indexes of the items that match the query, best first.
    public static func results(for query: String, in items: [SearchItem], fuzzy: Bool, learned: Learned?) -> [Int] {
        let q = normalize(query)
        guard !q.isEmpty else { return [] }
        let compact = q.filter { !$0.isWhitespace }
        let last = learned?.lastSelection[q]

        var matches: [(index: Int, rank: MatchRank)] = []
        for (index, item) in items.enumerated() {
            if let rank = rank(q, compact, item, fuzzy: fuzzy) { matches.append((index, rank)) }
        }
        matches.sort { a, b in
            if a.rank != b.rank { return a.rank < b.rank }
            let x = items[a.index], y = items[b.index]
            if let last, (x.id == last) != (y.id == last) { return x.id == last }
            let countX = learned?.selections[x.id] ?? 0, countY = learned?.selections[y.id] ?? 0
            if countX != countY { return countX > countY }
            switch x.title.localizedStandardCompare(y.title) {
            case .orderedAscending: return true
            case .orderedDescending: return false
            case .orderedSame: return x.id < y.id
            }
        }
        return matches.map(\.index)
    }

    static func rank(_ q: String, _ compact: String, _ item: SearchItem, fuzzy: Bool) -> MatchRank? {
        if item.exactShortcutOnly {
            return item.shortcuts.contains { $0.text == q } ? .shortcutExact : nil
        }
        var best: MatchRank?
        for (texts, exact) in [(item.shortcuts, MatchRank.shortcutExact), (item.names, .nameExact)] {
            for text in texts {
                if let rank = rank(q, compact, text, fuzzy: fuzzy, exact: exact), best.map({ rank < $0 }) ?? true {
                    best = rank
                }
            }
        }
        for synonym in item.synonyms where synonym.hasPrefix(q) {
            let rank: MatchRank = synonym == q ? .synonymExact : .synonymPrefix
            if best.map({ rank < $0 }) ?? true { best = rank }
        }
        return best
    }

    static func rank(_ q: String, _ compact: String, _ m: MatchText, fuzzy: Bool, exact: MatchRank) -> MatchRank? {
        if m.text == q { return exact }
        if m.text.hasPrefix(q) { return .prefix }
        if exact == .nameExact, m.laterWords.contains(where: { m.text[$0...].hasPrefix(q) }) { return .laterWordPrefix }
        if fuzzy, compact.count >= 2, m.initials.count >= 2, m.initials.hasPrefix(compact) { return .initials }
        if m.text.contains(q) { return .contiguous }
        if fuzzy, isSubsequence(compact, of: m.text) { return .inOrder }
        return nil
    }

    static func isSubsequence(_ needle: String, of haystack: String) -> Bool {
        var remaining = needle[...]
        for c in haystack where c == remaining.first {
            remaining = remaining.dropFirst()
            if remaining.isEmpty { return true }
        }
        return remaining.isEmpty
    }
}
