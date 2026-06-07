//
//  InterpretationEngine.swift
//  MedRead
//
//  The technical core: turns unordered OCR strings into a confidence-scored
//  structured record { name, strength, expiry, batch?, manufacturer? }.
//
//  Strategy (per spec §8):
//   1. Pattern matching — regex for strength and dates (deterministic, the
//      safety-critical numeric fields).
//   2. Dictionary / fuzzy match — isolate the real brand name from noise using
//      the brand→salt dictionary, and resolve the active ingredient (salt).
//   3. Confidence & honesty — never present a low-confidence safety-critical
//      field as certain.
//
//  This type is intentionally PURE: it takes `[String]` and a dictionary, and
//  returns a value type. No Vision, no UIKit, no I/O. That is what makes it
//  unit-testable and reusable (e.g. a future "read anything" mode).
//

import Foundation

nonisolated struct InterpretationEngine: Sendable {
    /// Indexed matcher built (lazily, off the main actor) from the dictionary.
    private let index: BrandIndex

    init(dictionary: BrandDictionary) {
        self.index = BrandIndex(provider: dictionary.entries)
    }

    init(index: BrandIndex) {
        self.index = index
    }

    // MARK: - Public entry point

    func interpret(lines rawLines: [String]) -> InterpretedMedicine {
        // Clean & keep non-empty lines.
        let lines = rawLines
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        var result = InterpretedMedicine(rawLines: lines)
        var classified = Set<Int>()   // indices consumed by a structured field

        // 1. Strength (deterministic).
        if let (idx, field) = parseStrength(in: lines) {
            result.strength = field
            classified.insert(idx)
        }

        // 2. Dates — discriminate EXP vs MFG.
        if let (idx, field) = parseExpiry(in: lines) {
            result.expiry = field
            classified.insert(idx)
        }

        // 3. Batch / lot.
        if let (idx, field) = parseBatch(in: lines) {
            result.batch = field
            classified.insert(idx)
        }

        // 4. Manufacturer.
        if let (idx, field) = parseManufacturer(in: lines) {
            result.manufacturer = field
            classified.insert(idx)
        }

        // 5. Name via fuzzy dictionary match over the remaining lines.
        let (name, salt) = parseName(in: lines, excluding: classified)
        result.name = name
        result.matchedSalt = salt

        return result
    }

    // MARK: - Strength

    private func parseStrength(in lines: [String]) -> (Int, InterpretedField<String>)? {
        let pattern = /(\d+(?:\.\d+)?)\s*(mg|mcg|ml|iu|g)\b/.ignoresCase()
        for (i, line) in lines.enumerated() {
            if let match = line.firstMatch(of: pattern) {
                let amount = String(match.1)
                let unit = String(match.2).lowercased() == "iu" ? "IU" : String(match.2).lowercased()
                let value = "\(amount) \(unit)"
                // Clean, unambiguous numeric+unit match is high confidence.
                return (i, InterpretedField(value: value, confidence: 0.95))
            }
        }
        return nil
    }

    // MARK: - Dates (expiry vs manufacture)

    private static let monthNames: [String: Int] = [
        "jan": 1, "feb": 2, "mar": 3, "apr": 4, "may": 5, "jun": 6,
        "jul": 7, "aug": 8, "sep": 9, "oct": 10, "nov": 11, "dec": 12,
    ]

    private func parseExpiry(in lines: [String]) -> (Int, InterpretedField<Date>)? {
        var keyworded: (Int, Date)?
        var bare: (Int, Date)?

        for (i, line) in lines.enumerated() {
            let lower = line.lowercased()
            let isMfg = lower.contains("mfg") || lower.contains("mfd")
                || lower.contains("manufactur") || lower.contains("mft")
            let isExp = lower.contains("exp") || lower.contains("use by")
                || lower.contains("use before") || lower.contains("best before")

            guard let date = Self.firstDate(in: line) else { continue }

            if isExp && !isMfg {
                keyworded = (i, date)
                break // an explicit expiry keyword wins immediately
            } else if isMfg {
                continue // manufacture date — never treat as expiry
            } else if bare == nil {
                bare = (i, date)
            }
        }

        if let (i, date) = keyworded {
            return (i, InterpretedField(value: date, confidence: 0.92))
        }
        if let (i, date) = bare {
            // A bare date with no EXP keyword is genuinely ambiguous → flag it.
            return (i, InterpretedField(value: date, confidence: 0.5))
        }
        return nil
    }

    /// Parses the first month/year date in a line, returning the *last day* of
    /// that month (medicine expiry convention) at the start of day.
    static func firstDate(in line: String) -> Date? {
        // Numeric: MM/YY or MM/YYYY (also - or . separators).
        if let match = line.firstMatch(of: /(\d{1,2})\s*[\/\-.]\s*(\d{2,4})/) {
            if let month = Int(match.1), let year = normalizeYear(Int(match.2) ?? -1),
               (1...12).contains(month) {
                return endOfMonth(month: month, year: year)
            }
        }
        // Month name: "JUN 2026", "Jun 26".
        if let match = line.firstMatch(of: /([A-Za-z]{3,})\s*[,]?\s*(\d{2,4})/) {
            let key = String(match.1).lowercased().prefix(3)
            if let month = monthNames[String(key)], let year = normalizeYear(Int(match.2) ?? -1) {
                return endOfMonth(month: month, year: year)
            }
        }
        return nil
    }

    private static func normalizeYear(_ year: Int) -> Int? {
        guard year >= 0 else { return nil }
        if year >= 100 { return year }          // 2026
        if year < 100 { return 2000 + year }    // 26 -> 2026
        return nil
    }

    private static func endOfMonth(month: Int, year: Int) -> Date? {
        var comps = DateComponents()
        comps.year = year
        comps.month = month
        comps.day = 1
        let cal = Calendar(identifier: .gregorian)
        guard let first = cal.date(from: comps),
              let range = cal.range(of: .day, in: .month, for: first),
              let last = cal.date(bySetting: .day, value: range.count, of: first) else {
            return nil
        }
        return cal.startOfDay(for: last)
    }

    // MARK: - Batch / lot

    private func parseBatch(in lines: [String]) -> (Int, InterpretedField<String>)? {
        let pattern = /(?:b\.?\s*no\.?|batch\s*no\.?|batch|lot\s*no\.?|lot|b\/no)\s*[:.]?\s*([A-Za-z0-9\-]{2,})/.ignoresCase()
        for (i, line) in lines.enumerated() {
            if let match = line.firstMatch(of: pattern) {
                let value = String(match.1).uppercased()
                return (i, InterpretedField(value: value, confidence: 0.85))
            }
        }
        return nil
    }

    // MARK: - Manufacturer

    private static let manufacturerMarkers = [
        "pharma", "laboratories", "labs", "ltd", "limited", "pvt",
        "private", "healthcare", "remedies", "lifesciences", "industries", "inc",
    ]

    private func parseManufacturer(in lines: [String]) -> (Int, InterpretedField<String>)? {
        for (i, line) in lines.enumerated() {
            let lower = line.lowercased()
            if Self.manufacturerMarkers.contains(where: { lower.contains($0) }) {
                return (i, InterpretedField(value: line, confidence: 0.7))
            }
        }
        return nil
    }

    // MARK: - Name (fuzzy dictionary match)

    private func parseName(in lines: [String], excluding classified: Set<Int>)
        -> (InterpretedField<String>?, String?) {
        // Build candidate strings from the unclassified lines: the whole line and
        // each word token (OCR often packs the brand on a line with extra words).
        var candidates: [String] = []
        for (i, line) in lines.enumerated() where !classified.contains(i) {
            candidates.append(line)
            candidates.append(contentsOf: line.split(separator: " ").map(String.init))
        }

        if let best = index.bestMatch(for: candidates),
           best.score >= InterpretationThresholds.nameMatchFloor {
            // Map similarity onto a confidence that crosses the "reliable" line
            // exactly at `nameMatchReliable`.
            let confidence = best.score >= InterpretationThresholds.nameMatchReliable
                ? max(best.score, InterpretationThresholds.reliable)
                : best.score * 0.9   // keep sub-reliable matches below the bar
            let salt = best.salt.isEmpty ? nil : best.salt
            return (InterpretedField(value: best.brand, confidence: confidence), salt)
        }

        // No dictionary hit — fall back to the most prominent unclassified line
        // as a best-guess name, clearly flagged as unreliable (salt unknown).
        if let guess = bestGuessLine(in: lines, excluding: classified) {
            return (InterpretedField(value: guess, confidence: 0.45), nil)
        }
        return (nil, nil)
    }

    /// Picks the longest mostly-alphabetic unclassified line as a name guess.
    private func bestGuessLine(in lines: [String], excluding classified: Set<Int>) -> String? {
        lines.enumerated()
            .filter { !classified.contains($0.offset) }
            .map(\.element)
            .filter { line in
                let letters = line.filter(\.isLetter).count
                return letters >= 3 && letters >= line.count / 2
            }
            .max(by: { $0.count < $1.count })
    }
}
