//
//  TemplateDetector.swift
//  Clippy
//
//  Notices when you keep copying the *same shape* of text with only the
//  details changed — invoice lines, order confirmations, form answers,
//  standard replies — and offers to turn that shape into a reusable
//  template with fill-in blanks.
//
//  How it works, cheaply and locally:
//    1. Each captured text is reduced to a "skeleton" by replacing the
//       variable bits (numbers, dates, emails, URLs, money, times) with
//       placeholder tokens. "Invoice #1042 due 2026-07-01 — $250.00"
//       and "Invoice #1043 due 2026-08-15 — $99.50" both become
//       "Invoice #⟨num⟩ due ⟨date⟩ — ⟨money⟩".
//    2. Keep fingerprints and history IDs for distinct examples for 14 days.
//    3. Offer at most one pattern per day, only when the menu opens.
//
//  No network, no CoreData, no AI here — this is pure pattern bookkeeping.
//  The actual template text is generated later (TemplateDetector only
//  decides *when* to offer it).
//

import Foundation
import CryptoKit

@MainActor
final class TemplateDetector {
    static let shared = TemplateDetector(defaults: .standard)

    private static let day: TimeInterval = 86_400
    private static let threshold = 3
    private static let storeKey = "templateDetector.v2"
    private let defaults: UserDefaults

    // Never keep a second plaintext copy after an item is locked or deleted.
    private struct Sample: Codable {
        let id: UUID
        let fingerprint: String
        let date: Date
    }

    private struct State: Codable {
        var patterns: [String: [Sample]] = [:]
        var nextAllowed = Date.distantPast
        var suppressed: [String: Date] = [:]
    }

    private var state = State()

    init(defaults: UserDefaults) {
        self.defaults = defaults
        let decoder = JSONDecoder()
        if let data = defaults.data(forKey: Self.storeKey),
           let saved = try? decoder.decode(State.self, from: data) {
            state = saved
        } else if let data = defaults.data(forKey: "templateDetectorSuppressed.v1"),
                  let dates = try? decoder.decode([String: Date].self, from: data) {
            state.nextAllowed = dates.values.max() ?? .distantPast
            save()
        }
        // Retire the old plaintext cache and queue, respecting prior dismissals.
        for key in ["templateDetectorStore.v1", "templateDetectorPending.v1", "templateDetectorSuppressed.v1"] {
            defaults.removeObject(forKey: key)
        }
    }

    func observe(_ text: String, id: UUID, now: Date = .now) {
        guard now >= state.nextAllowed, text.utf8.count <= 4_800 else { return }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (24...1200).contains(trimmed.count) else { return }
        let skeleton = Self.skeletonize(trimmed)
        guard skeleton.contains("⟨"), fixedCharCount(skeleton) >= 12 else { return }
        let key = Self.hash(skeleton)
        guard now >= (state.suppressed[key] ?? .distantPast) else { return }

        prune(now: now)
        let fingerprint = Self.fingerprint(trimmed)
        var samples = state.patterns[key] ?? []
        samples.removeAll { $0.fingerprint == fingerprint || $0.id == id }
        samples.insert(Sample(id: id, fingerprint: fingerprint, date: now), at: 0)
        state.patterns[key] = Array(samples.prefix(5))
        if state.patterns.count > 200,
           let oldest = state.patterns.min(by: { $0.value[0].date < $1.value[0].date }) {
            state.patterns.removeValue(forKey: oldest.key)
        }
        save()
    }

    /// Only the popover opening consumes a suggestion. No backlog after it closes.
    func takeSuggestion(now: Date = .now, resolve: (UUID) -> String?) -> [UUID]? {
        guard now >= state.nextAllowed else { return nil }
        prune(now: now)
        let candidates = state.patterns.filter { $0.value.count >= Self.threshold }
            .sorted { $0.value[0].date > $1.value[0].date }
        for (key, samples) in candidates {
            let ids = samples.compactMap { sample -> UUID? in
                guard let text = resolve(sample.id),
                      Self.fingerprint(text) == sample.fingerprint else { return nil }
                return sample.id
            }
            guard ids.count >= Self.threshold else { continue }
            state.nextAllowed = now.addingTimeInterval(Self.day)
            state.suppressed[key] = now.addingTimeInterval(14 * Self.day)
            state.patterns.removeAll()
            save()
            return ids
        }
        return nil
    }

    func snooze(now: Date = .now) {
        state.nextAllowed = now.addingTimeInterval(7 * Self.day)
        resetCandidates()
    }

    func resetCandidates() {
        state.patterns.removeAll()
        save()
    }

    private func prune(now: Date) {
        let cutoff = now.addingTimeInterval(-14 * Self.day)
        state.suppressed = state.suppressed.filter { $0.value > now }
        state.patterns = state.patterns.compactMapValues { samples in
            let recent = samples.filter { $0.date >= cutoff }
            return recent.isEmpty ? nil : recent
        }
    }

    private func save() {
        defaults.set(try? JSONEncoder().encode(state), forKey: Self.storeKey)
    }

    private static func fingerprint(_ text: String) -> String {
        hash(text.lowercased().split(whereSeparator: \.isWhitespace).joined(separator: " "))
    }

    // MARK: Normalization

    private static let detector: NSDataDetector? = {
        let types: NSTextCheckingResult.CheckingType = [.date, .link, .phoneNumber, .address]
        return try? NSDataDetector(types: types.rawValue)
    }()

    /// Reduce text to its structural skeleton by masking the parts that
    /// tend to vary between copies.
    static func skeletonize(_ text: String) -> String {
        var s = text

        // Data-detector passes first (dates, links, phones, addresses) —
        // replace from the end so ranges stay valid.
        if let detector = detector {
            let ns = s as NSString
            let matches = detector.matches(in: s, range: NSRange(location: 0, length: ns.length))
            let mutable = ns.mutableCopy() as! NSMutableString
            for match in matches.reversed() {
                let token: String
                switch match.resultType {
                case .date:        token = "⟨date⟩"
                case .link:        token = "⟨link⟩"
                case .phoneNumber: token = "⟨phone⟩"
                case .address:     token = "⟨addr⟩"
                default:           token = "⟨x⟩"
                }
                mutable.replaceCharacters(in: match.range, with: token)
            }
            s = mutable as String
        }

        // Regex passes for the bits data detectors miss.
        s = replace(s, pattern: "[\\w.+-]+@[\\w-]+\\.[\\w.-]+", with: "⟨email⟩")           // emails
        s = replace(s, pattern: "[$€£₺¥]\\s?\\d[\\d.,]*", with: "⟨money⟩")                 // currency
        s = replace(s, pattern: "\\d{1,2}:\\d{2}(?::\\d{2})?\\s?(?:[AaPp][Mm])?", with: "⟨time⟩") // times
        s = replace(s, pattern: "#?\\d[\\d.,/-]*", with: "⟨num⟩")                          // numbers / ids
        s = replace(s, pattern: "⟨num⟩(?:\\s*⟨num⟩)+", with: "⟨num⟩")                       // collapse runs
        s = replace(s, pattern: "\\s+", with: " ")                                          // whitespace

        return s.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private static func replace(_ text: String, pattern: String, with token: String) -> String {
        guard let re = try? NSRegularExpression(pattern: pattern) else { return text }
        let range = NSRange(text.startIndex..., in: text)
        return re.stringByReplacingMatches(in: text, range: range, withTemplate: token)
    }

    private static func hash(_ s: String) -> String {
        let digest = SHA256.hash(data: Data(s.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    /// Count of characters that are neither placeholder tokens nor spaces
    /// — the "fixed" signal that makes a skeleton specific.
    private func fixedCharCount(_ skeleton: String) -> Int {
        let stripped = Self.replace(skeleton, pattern: "⟨[a-z]+⟩", with: "")
        return stripped.filter { !$0.isWhitespace }.count
    }
}
