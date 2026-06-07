//
//  StringSimilarity.swift
//  MedRead
//
//  Levenshtein-based fuzzy matching used to isolate the real drug/brand name
//  from OCR noise (manufacturer, batch, dosage strings). Pure and Sendable.
//

import Foundation

nonisolated enum StringSimilarity {
    /// Normalises a candidate string for comparison: lowercase, strip accents,
    /// drop anything that isn't a letter or digit.
    static func normalize(_ string: String) -> String {
        let folded = string.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
        return String(folded.unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) })
            .lowercased()
    }

    /// Classic Levenshtein edit distance between two strings.
    static func levenshtein(_ a: String, _ b: String) -> Int {
        let aChars = Array(a)
        let bChars = Array(b)
        if aChars.isEmpty { return bChars.count }
        if bChars.isEmpty { return aChars.count }

        var previous = Array(0...bChars.count)
        var current = [Int](repeating: 0, count: bChars.count + 1)

        for i in 1...aChars.count {
            current[0] = i
            for j in 1...bChars.count {
                let cost = aChars[i - 1] == bChars[j - 1] ? 0 : 1
                current[j] = min(
                    previous[j] + 1,        // deletion
                    current[j - 1] + 1,     // insertion
                    previous[j - 1] + cost  // substitution
                )
            }
            swap(&previous, &current)
        }
        return previous[bChars.count]
    }

    /// Similarity in 0...1 (1 = identical) after normalisation.
    static func similarity(_ a: String, _ b: String) -> Double {
        let na = normalize(a)
        let nb = normalize(b)
        if na.isEmpty || nb.isEmpty { return 0 }
        if na == nb { return 1 }
        let distance = levenshtein(na, nb)
        let maxLen = max(na.count, nb.count)
        return 1.0 - (Double(distance) / Double(maxLen))
    }
}
