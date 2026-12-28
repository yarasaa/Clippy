//
//  SensitiveDataDetector.swift
//  Clippy
//
//  Pattern-based scan for sensitive data in OCR-extracted text:
//  credit card numbers, IBANs, API keys, Turkish national IDs.
//  Powers the "🔒 Encrypt this?" suggestion that appears on image
//  cards whose OCR turned up something the user probably shouldn't
//  leave in plain clipboard history.
//
//  Conservative by design: we'd rather miss a match than show false
//  "this looks like a credit card" prompts on every receipt or
//  product code. Each detector uses both a syntactic pattern AND a
//  validation step (Luhn for cards, IBAN checksum, etc.) so the
//  signal-to-noise stays high.
//

import Foundation

nonisolated struct SensitiveHit: Equatable, Hashable {
    enum Kind: String, Codable {
        case creditCard
        case iban
        case apiKey
        case tcKimlik   // Turkish national identification number

        var displayLabel: String {
            switch self {
            case .creditCard: return "Credit card"
            case .iban:       return "IBAN"
            case .apiKey:     return "API key"
            case .tcKimlik:   return "TC kimlik"
            }
        }

        var iconName: String {
            switch self {
            case .creditCard: return "creditcard"
            case .iban:       return "building.columns"
            case .apiKey:     return "key"
            case .tcKimlik:   return "person.text.rectangle"
            }
        }
    }
    let kind: Kind
    let snippet: String
}

nonisolated enum SensitiveDataDetector {
    struct Occurrence {
        let hit: SensitiveHit
        let range: Range<String.Index>
        let normalized: String
    }

    /// Badges count distinct values. Redaction needs every occurrence.
    static func scan(_ text: String) -> [SensitiveHit] {
        var seen = Set<String>()
        return occurrences(in: text).compactMap {
            seen.insert("\($0.hit.kind.rawValue):\($0.normalized)").inserted ? $0.hit : nil
        }
    }

    // A screenshot can contain hundreds of lines. Compile each pattern once.
    private static let cardPattern = try? NSRegularExpression(pattern: #"(?<!\d)\d(?:(?! \d{1,2}/\d{2})[ -]?\d){12,18}(?!\d)"#)
    private static let ibanPattern = try? NSRegularExpression(pattern: #"\b(?=([A-Za-z]{2}[0-9]{2}[A-Za-z0-9 ]{10,40}\b))"#)
    private static let identityPattern = try? NSRegularExpression(pattern: #"(?<!\d)(?:\d{11}|\d{3} \d{3} \d{3} \d{2})(?!\d)"#)
    private static let tokenPattern: NSRegularExpression? = {
        // One regex so a prefixed key inside an assignment has one cover.
        let assignment = #"(?i:\b(?:api[_-]?key|secret|token|password)\s*[:=]\s*['"]?[A-Za-z0-9_+/=-]{20,}['"]?)"#
        let token = #"\b(?:sk|pk|ghp|ghs|AIza|AKIA|xox[bp])[-_][A-Za-z0-9_-]{20,}\b"#
        return try? NSRegularExpression(pattern: assignment + "|" + token)
    }()

    static func occurrences(in text: String) -> [Occurrence] {
        guard !text.isEmpty else { return [] }
        var hits: [Occurrence] = []
        func add(_ kind: SensitiveHit.Kind, _ range: Range<String.Index>, _ normalized: String) {
            let hit = SensitiveHit(kind: kind, snippet: String(text[range]))
            hits.append(Occurrence(hit: hit, range: range, normalized: normalized))
        }

        // Don't consume an adjacent expiration date as extra card digits.
        for range in matches(of: cardPattern, in: text) {
            let digits = text[range].filter(\.isNumber)
            if digits.contains(where: { $0 != "0" }), luhnValid(digits) {
                add(.creditCard, range, digits)
            }
        }

        // Look ahead so trailing words or another IBAN cannot consume the
        // next match. Try word boundaries from the end until mod-97 passes.
        for range in matches(of: ibanPattern, in: text, group: 1) {
            var candidate = text[range]
            while candidate.count >= 15 {
                let normalized = candidate.filter { $0 != " " }.uppercased()
                if ibanValid(normalized) {
                    add(.iban, candidate.startIndex..<candidate.endIndex, normalized)
                    break
                }
                guard let space = candidate.lastIndex(of: " ") else { break }
                candidate = candidate[..<space]
            }
        }

        for range in matches(of: identityPattern, in: text) {
            let digits = text[range].filter(\.isNumber)
            if tcKimlikValid(digits) { add(.tcKimlik, range, digits) }
        }

        for range in matches(of: tokenPattern, in: text) {
            add(.apiKey, range, String(text[range]))
        }
        return hits
    }

    private static func matches(of regex: NSRegularExpression?, in text: String, group: Int = 0) -> [Range<String.Index>] {
        guard let regex else { return [] }
        return regex.matches(in: text, range: NSRange(text.startIndex..., in: text)).compactMap {
            Range($0.range(at: group), in: text)
        }
    }

    // MARK: - Validators

    /// Standard Luhn check for credit-card numbers.
    private static func luhnValid(_ digitsOnly: String) -> Bool {
        let digits = digitsOnly.reversed().compactMap { Int(String($0)) }
        guard digits.count == digitsOnly.count else { return false }
        var sum = 0
        for (i, d) in digits.enumerated() {
            if i % 2 == 1 {
                let doubled = d * 2
                sum += doubled > 9 ? doubled - 9 : doubled
            } else {
                sum += d
            }
        }
        return sum % 10 == 0
    }

    /// IBAN mod-97 checksum (ISO 13616). Moves first 4 chars to the
    /// end, converts letters to digits (A=10, B=11, …), the whole
    /// thing must be ≡ 1 (mod 97).
    private static func ibanValid(_ iban: String) -> Bool {
        guard iban.count >= 15, iban.count <= 34 else { return false }
        let rearranged = String(iban.dropFirst(4)) + String(iban.prefix(4))
        var numericString = ""
        for ch in rearranged {
            if ch.isLetter {
                guard let ascii = ch.asciiValue else { return false }
                numericString += String(Int(ascii) - 55) // A=10
            } else if ch.isNumber {
                numericString.append(ch)
            } else {
                return false
            }
        }
        // Streaming mod-97 — the assembled int can overflow Int64.
        var remainder = 0
        for ch in numericString {
            guard let d = ch.wholeNumberValue else { return false }
            remainder = (remainder * 10 + d) % 97
        }
        return remainder == 1
    }

    /// Documented Turkish national ID validation: 11 digits, first
    /// can't be 0, plus two checksum rules on digits 10 and 11.
    private static func tcKimlikValid(_ id: String) -> Bool {
        let digits = id.compactMap { Int(String($0)) }
        guard digits.count == 11, digits[0] != 0 else { return false }
        let oddSum = digits[0] + digits[2] + digits[4] + digits[6] + digits[8]
        let evenSum = digits[1] + digits[3] + digits[5] + digits[7]
        // Swift's remainder can be negative. The check digit is modulo 10.
        let remainder = (oddSum * 7 - evenSum) % 10
        let check10 = (remainder + 10) % 10
        let check11 = (digits[0...9].reduce(0, +)) % 10
        return check10 == digits[9] && check11 == digits[10]
    }
}
