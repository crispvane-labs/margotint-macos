import Foundation

/// Linear-time Boolean & standard search operator parser for Help search.
/// Supports: AND, OR, NOT, shorthand -exclusion, parentheses (...), exact phrases "...",
/// truncation (*), and single-character wildcards (? / #) without regex ReDoS.
public enum BooleanSearchParser {
    public static let maxQueryLength = 256

    private enum Token: Equatable {
        case lparen
        case rparen
        case and
        case or
        case not
        case phrase(String)
        case term(String)
    }

    private indirect enum Node: Sendable {
        case term(String)
        case phrase(String)
        case not(Node)
        case and(Node, Node)
        case or(Node, Node)
    }

    public static func compile(_ query: String) -> @Sendable (String) -> Bool {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return { _ in true } }

        let bounded = String(trimmed.prefix(maxQueryLength))
            .replacingOccurrences(of: "\u{201C}", with: "\"")
            .replacingOccurrences(of: "\u{201D}", with: "\"")
        let tokens = tokenize(bounded)
        guard !tokens.isEmpty, let ast = parse(tokens) else {
            return { _ in true }
        }
        return { text in
            evaluate(ast, against: text)
        }
    }

    private static func tokenize(_ query: String) -> [Token] {
        var tokens: [Token] = []
        let chars = Array(query)
        var i = 0

        while i < chars.count {
            let ch = chars[i]
            if ch.isWhitespace {
                i += 1
                continue
            }
            if ch == "(" {
                tokens.append(.lparen)
                i += 1
                continue
            }
            if ch == ")" {
                tokens.append(.rparen)
                i += 1
                continue
            }
            if ch == "\"" {
                i += 1
                var phrase = ""
                while i < chars.count && chars[i] != "\"" {
                    phrase.append(chars[i])
                    i += 1
                }
                if i < chars.count && chars[i] == "\"" {
                    i += 1
                }
                let clean = phrase.trimmingCharacters(in: .whitespacesAndNewlines)
                if !clean.isEmpty {
                    tokens.append(.phrase(clean))
                }
                continue
            }
            if ch == "-" && i + 1 < chars.count && !chars[i + 1].isWhitespace {
                tokens.append(.not)
                i += 1
                continue
            }

            var word = ""
            while i < chars.count && !chars[i].isWhitespace && chars[i] != "(" && chars[i] != ")" && chars[i] != "\"" {
                word.append(chars[i])
                i += 1
            }

            switch word.uppercased() {
            case "AND": tokens.append(.and)
            case "OR": tokens.append(.or)
            case "NOT": tokens.append(.not)
            default:
                if !word.isEmpty {
                    tokens.append(.term(word))
                }
            }
        }
        return tokens
    }

    private static func parse(_ tokens: [Token]) -> Node? {
        var pos = 0

        func peek() -> Token? { pos < tokens.count ? tokens[pos] : nil }
        func consume() -> Token? {
            guard pos < tokens.count else { return nil }
            defer { pos += 1 }
            return tokens[pos]
        }

        func parseOr() -> Node? {
            var left = parseAnd()
            while peek() == .or {
                _ = consume()
                let right = parseAnd()
                if let l = left, let r = right {
                    left = .or(l, r)
                } else {
                    left = left ?? right
                }
            }
            return left
        }

        func parseAnd() -> Node? {
            var left = parseUnary()
            while let next = peek() {
                if next == .and {
                    _ = consume()
                    let right = parseUnary()
                    if let l = left, let r = right {
                        left = .and(l, r)
                    } else {
                        left = left ?? right
                    }
                } else if case .term = next {
                    let right = parseUnary()
                    if let l = left, let r = right { left = .and(l, r) } else { left = left ?? right }
                } else if case .phrase = next {
                    let right = parseUnary()
                    if let l = left, let r = right { left = .and(l, r) } else { left = left ?? right }
                } else if next == .lparen || next == .not {
                    let right = parseUnary()
                    if let l = left, let r = right { left = .and(l, r) } else { left = left ?? right }
                } else {
                    break
                }
            }
            return left
        }

        func parseUnary() -> Node? {
            if peek() == .not {
                _ = consume()
                if let operand = parseUnary() {
                    return .not(operand)
                }
                return nil
            }
            return parsePrimary()
        }

        func parsePrimary() -> Node? {
            guard let tok = peek() else { return nil }
            switch tok {
            case .lparen:
                _ = consume()
                let inner = parseOr()
                if peek() == .rparen { _ = consume() }
                return inner
            case .term(let word):
                _ = consume()
                return .term(word)
            case .phrase(let phrase):
                _ = consume()
                return .phrase(phrase)
            default:
                _ = consume()
                return nil
            }
        }

        var ast = parseOr()
        while let rem = peek() {
            if rem == .rparen {
                _ = consume()
                continue
            }
            if rem == .and { _ = consume() }
            let right = parseOr()
            if let l = ast, let r = right {
                ast = .and(l, r)
            } else {
                ast = ast ?? right
            }
        }
        return ast
    }

    private static func evaluate(_ node: Node, against text: String) -> Bool {
        switch node {
        case .term(let pattern):
            if pattern.contains("*") || pattern.contains("?") || pattern.contains("#") {
                return matchesWildcard(pattern, in: text)
            }
            return text.range(of: pattern, options: .caseInsensitive) != nil
        case .phrase(let phrase):
            let normalizedText = text.lowercased().split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
            let normalizedPhrase = phrase.lowercased().split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
            return normalizedText.contains(normalizedPhrase)
        case .not(let inner):
            return !evaluate(inner, against: text)
        case .and(let l, let r):
            return evaluate(l, against: text) && evaluate(r, against: text)
        case .or(let l, let r):
            return evaluate(l, against: text) || evaluate(r, against: text)
        }
    }

    /// O(text * pattern) NFA whole-word wildcard matcher.
    private static func matchesWildcard(_ pattern: String, in text: String) -> Bool {
        let pat = Array(pattern.lowercased())
        let str = Array(text.lowercased())

        func isWord(_ ch: Character?) -> Bool {
            guard let c = ch else { return false }
            return c.isLetter || c.isNumber || c == "_"
        }

        func addState(_ states: inout Set<Int>, _ pos: Int) {
            states.insert(pos)
            var p = pos
            while p < pat.count && pat[p] == "*" {
                states.insert(p + 1)
                p += 1
            }
        }

        var states: Set<Int> = []
        for i in 0...str.count {
            let prevChar: Character? = i > 0 ? str[i - 1] : nil
            let currChar: Character? = i < str.count ? str[i] : nil

            if !isWord(prevChar) {
                addState(&states, 0)
            }
            if states.contains(pat.count) && !isWord(currChar) {
                return true
            }
            guard let ch = currChar else { break }

            var next: Set<Int> = []
            for pos in states where pos < pat.count {
                let p = pat[pos]
                if p == "*" {
                    if isWord(ch) || ch == "-" {
                        addState(&next, pos)
                    }
                } else if p == "?" || p == "#" {
                    if ch != "\n" {
                        addState(&next, pos + 1)
                    }
                } else if p == ch {
                    addState(&next, pos + 1)
                }
            }
            states = next
        }
        return false
    }
}
