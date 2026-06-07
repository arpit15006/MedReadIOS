//
//  BundledKnowledgeProvider.swift
//  MedRead
//
//  Offline-first KnowledgeProvider backed by a bundled SAMPLE JSON dataset.
//  This is the default for the Launch Slice — it works with no network and no
//  account, preserving the privacy story (nothing leaves the device).
//

import Foundation

nonisolated struct BundledKnowledgeProvider: KnowledgeProvider {
    /// One decoded knowledge record from the bundled file. `sideEffects` and
    /// `therapeuticClass` are optional so both the rich derived file and the
    /// minimal sample file decode.
    private struct Entry: Codable {
        let salt: String
        let uses: String
        var sideEffects: [String]?
        var therapeuticClass: String?
        let source: String
    }

    private let bySalt: [String: Entry]

    init(bundle: Bundle = .main) {
        var map: [String: Entry] = [:]
        // Prefer the full derived knowledge file; fall back to the small sample.
        for name in ["salt_uses", "salt_uses_sample"] {
            guard let url = bundle.url(forResource: name, withExtension: "json"),
                  let data = try? Data(contentsOf: url),
                  let entries = try? JSONDecoder().decode([Entry].self, from: data) else {
                continue
            }
            for entry in entries where map[Self.key(entry.salt)] == nil {
                map[Self.key(entry.salt)] = entry
            }
            break
        }
        bySalt = map
    }

    func uses(forSalt salt: String) async -> MedicineKnowledge? {
        // Try an exact (normalised) match first.
        if let entry = bySalt[Self.key(salt)] {
            return knowledge(from: entry, requestedSalt: salt)
        }
        // For combination salts ("Ibuprofen + Paracetamol"), fall back to the
        // first recognised component so the user still learns something useful.
        let components = salt
            .components(separatedBy: CharacterSet(charactersIn: "+/,"))
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        for component in components {
            if let entry = bySalt[Self.key(component)] {
                return knowledge(from: entry, requestedSalt: salt)
            }
        }
        return nil
    }

    private func knowledge(from entry: Entry, requestedSalt: String) -> MedicineKnowledge {
        MedicineKnowledge(
            salt: requestedSalt,
            usesText: entry.uses,
            sideEffects: entry.sideEffects ?? [],
            therapeuticClass: (entry.therapeuticClass?.isEmpty == false) ? entry.therapeuticClass : nil,
            sourceAttribution: entry.source,
            isSampleData: true
        )
    }

    private static func key(_ salt: String) -> String {
        salt.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
