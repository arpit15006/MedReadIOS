//
//  BrandIndex.swift
//  MedRead
//
//  A fast brand-name matcher over a large (~200k entry) dictionary.
//
//  A linear fuzzy scan over every entry on each capture would be far too slow,
//  so this builds three indexes once (lazily, off the main actor on first use):
//   • exact   — normalized full brand → entry
//   • token   — normalized word token → entries (handles multi-word brands)
//   • trigram — character 3-gram → entries (cheap candidate shortlisting)
//
//  A match resolves as: exact hit → specific-token hit → fuzzy (Levenshtein) over
//  a small trigram-derived shortlist. This keeps a capture's name lookup well
//  under a frame even with the full dataset loaded.
//

import Foundation

nonisolated final class BrandIndex: @unchecked Sendable {
    struct Match: Sendable {
        let brand: String
        let salt: String
        let score: Double
    }

    private let provider: @Sendable () -> [BrandSaltEntry]

    private let lock = NSLock()
    private var built = false
    private var entries: [BrandSaltEntry] = []
    private var norms: [String] = []
    private var exact: [String: Int] = [:]
    private var tokenMap: [String: [Int]] = [:]
    private var trigramMap: [String: [Int]] = [:]
    private var prefixMap: [String: [Int]] = [:]   // first 3 normalized chars → entries

    /// Trigram posting lists longer than this are skipped during shortlisting —
    /// they are too common to be discriminating and would blow up the candidate set.
    private static let commonTrigramCap = 6000
    /// Token postings larger than this are treated as non-specific (skipped for
    /// the high-confidence token-exact path).
    private static let specificTokenCap = 40
    /// Max trigram-ranked entries added to the fuzzy shortlist per candidate.
    private static let shortlistSize = 400
    /// Cap on how many same-prefix entries seed the fuzzy shortlist.
    private static let prefixBucketCap = 2500

    init(provider: @escaping @Sendable () -> [BrandSaltEntry]) {
        self.provider = provider
    }

    // MARK: - Build (lazy, thread-safe)

    private func ensureBuilt() {
        lock.lock()
        defer { lock.unlock() }
        guard !built else { return }

        let loaded = provider()
        var norms = [String]()
        norms.reserveCapacity(loaded.count)
        var exact = [String: Int](minimumCapacity: loaded.count)
        var tokenMap = [String: [Int]]()
        var trigramMap = [String: [Int]]()
        var prefixMap = [String: [Int]]()

        for (i, entry) in loaded.enumerated() {
            let n = StringSimilarity.normalize(entry.brand)
            norms.append(n)
            guard n.count >= 3 else { continue }
            if exact[n] == nil { exact[n] = i }
            prefixMap[String(n.prefix(3)), default: []].append(i)

            for raw in entry.brand.split(whereSeparator: { !$0.isLetter && !$0.isNumber }) {
                let t = StringSimilarity.normalize(String(raw))
                if t.count >= 3 { tokenMap[t, default: []].append(i) }
            }
            for g in Self.trigrams(n) { trigramMap[g, default: []].append(i) }
        }

        self.entries = loaded
        self.norms = norms
        self.exact = exact
        self.tokenMap = tokenMap
        self.trigramMap = trigramMap
        self.prefixMap = prefixMap
        self.built = true
    }

    // MARK: - Match

    /// Returns the best brand match across the given candidate strings (typically
    /// OCR lines and their word tokens), or nil if nothing is found at all.
    func bestMatch(for candidates: [String]) -> Match? {
        ensureBuilt()
        var best: Match?

        for candidate in candidates {
            let n = StringSimilarity.normalize(candidate)
            guard n.count >= 3 else { continue }

            // 1. Exact full-candidate match — unbeatable, return immediately.
            if let i = exact[n] {
                return Match(brand: entries[i].brand, salt: entries[i].salt, score: 1.0)
            }

            // 2. Specific token match (handles "Dolo" → "Dolo 650").
            if let list = tokenMap[n], list.count <= Self.specificTokenCap, let i = list.first {
                let m = Match(brand: entries[i].brand, salt: entries[i].salt, score: 0.95)
                if best == nil || m.score > best!.score { best = m }
                continue
            }

            // 3. Fuzzy over a trigram-derived shortlist.
            if let m = fuzzy(n), best == nil || m.score > best!.score {
                best = m
            }
        }
        return best
    }

    private func fuzzy(_ n: String) -> Match? {
        // Seed the shortlist with same-prefix entries (OCR usually gets the start
        // of a name right, even when a middle character is misread)…
        var shortlist = Set<Int>()
        if let bucket = prefixMap[String(n.prefix(3))] {
            shortlist.formUnion(bucket.prefix(Self.prefixBucketCap))
        }
        // …plus the entries sharing the most character trigrams (covers typos in
        // the first few characters, which the prefix bucket would miss).
        var overlap: [Int: Int] = [:]
        for g in Self.trigrams(n) {
            guard let list = trigramMap[g], list.count <= Self.commonTrigramCap else { continue }
            for i in list { overlap[i, default: 0] += 1 }
        }
        for (i, _) in overlap.sorted(by: { $0.value > $1.value }).prefix(Self.shortlistSize) {
            shortlist.insert(i)
        }
        guard !shortlist.isEmpty else { return nil }

        var best: Match?
        for i in shortlist {
            let sim = StringSimilarity.similarity(n, norms[i])
            if best == nil || sim > best!.score {
                best = Match(brand: entries[i].brand, salt: entries[i].salt, score: sim)
            }
        }
        return best
    }

    // MARK: - Helpers

    static func trigrams(_ normalized: String) -> [String] {
        let chars = Array(normalized)
        guard chars.count >= 3 else { return chars.isEmpty ? [] : [normalized] }
        var out = [String]()
        out.reserveCapacity(chars.count - 2)
        for i in 0...(chars.count - 3) {
            out.append(String(chars[i..<(i + 3)]))
        }
        return out
    }
}
