//
//  BrandDictionary.swift
//  MedRead
//
//  Brand → active-ingredient (salt) dictionary used for fuzzy name matching.
//
//  The bundled `brand_salt.json` is a real dataset of ~200k Indian medicine
//  brands with their compositions, derived from a public India medicines CSV.
//  Composition is best-effort parsed from messy source data, so a small number
//  of entries may have an imperfect or empty `salt`.
//
//  Swap discipline: this is still loaded behind the `BrandDictionary` protocol,
//  so a differently-licensed or cleaner dataset can replace it in one place.
//  (Note: "what is it used for" text is NOT in this dataset — see KnowledgeProvider.)
//

import Foundation

nonisolated struct BrandSaltEntry: Codable, Sendable, Hashable {
    let brand: String
    let salt: String
}

/// Source of brand→salt entries. Injected into the engine so it can be tested
/// without a bundle and swapped for another dataset.
protocol BrandDictionary: Sendable {
    /// Nonisolated so the engine/index can load entries off the main actor.
    nonisolated func entries() -> [BrandSaltEntry]
}

/// Loads the bundled dataset lazily (the file is ~10 MB, so it is parsed on
/// first use off the main actor, not at app launch). Falls back to a built-in
/// handful if the resource is missing so the app never crashes for lack of data.
nonisolated final class BundledBrandDictionary: BrandDictionary, @unchecked Sendable {
    private let bundle: Bundle
    private let lock = NSLock()
    private var cache: [BrandSaltEntry]?

    init(bundle: Bundle = .main) {
        self.bundle = bundle
    }

    func entries() -> [BrandSaltEntry] {
        lock.lock()
        defer { lock.unlock() }
        if let cache { return cache }
        let loaded = Self.load(from: bundle) ?? Self.fallback
        cache = loaded
        return loaded
    }

    private static func load(from bundle: Bundle) -> [BrandSaltEntry]? {
        // Prefer the full dataset; fall back to the small sample name if present.
        for name in ["brand_salt", "brand_salt_sample"] {
            if let url = bundle.url(forResource: name, withExtension: "json"),
               let data = try? Data(contentsOf: url),
               let decoded = try? JSONDecoder().decode([BrandSaltEntry].self, from: data) {
                return decoded
            }
        }
        return nil
    }

    /// Minimal built-in safety net (also handy for previews/tests).
    static let fallback: [BrandSaltEntry] = [
        BrandSaltEntry(brand: "Crocin", salt: "Paracetamol"),
        BrandSaltEntry(brand: "Dolo", salt: "Paracetamol"),
        BrandSaltEntry(brand: "Calpol", salt: "Paracetamol"),
        BrandSaltEntry(brand: "Augmentin", salt: "Amoxicillin + Clavulanic Acid"),
        BrandSaltEntry(brand: "Azithral", salt: "Azithromycin"),
        BrandSaltEntry(brand: "Pan", salt: "Pantoprazole"),
        BrandSaltEntry(brand: "Glycomet", salt: "Metformin"),
        BrandSaltEntry(brand: "Telma", salt: "Telmisartan"),
        BrandSaltEntry(brand: "Ecosprin", salt: "Aspirin"),
    ]
}
