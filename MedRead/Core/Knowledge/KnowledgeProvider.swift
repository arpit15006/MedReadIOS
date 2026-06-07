//
//  KnowledgeProvider.swift
//  MedRead
//
//  "What is this used for" lookup, keyed by active ingredient (salt).
//
//  IMPORTANT (per spec §6, §12):
//   • The app NEVER generates medical facts. This layer only returns text that
//     came from an attributed reference source.
//   • The bundled data here is clearly-labelled SAMPLE data (illustrative,
//     plain-language). Before release, replace it with a real, LICENSE-CLEAN
//     source (MedlinePlus / DailyMed / openFDA), keyed by salt. See README.
//   • Every returned fact carries a `sourceAttribution`, and the UI shows a
//     persistent "not medical advice" disclaimer alongside it.
//
//  The lookup is behind a protocol so the sample provider can be swapped for a
//  real dataset (or an opt-in Tier-2 online provider) without touching the UI.
//

import Foundation

/// A plain-language indication for an active ingredient, with attribution.
nonisolated struct MedicineKnowledge: Sendable, Equatable {
    /// The active ingredient this knowledge is about.
    let salt: String
    /// Plain-language "what it is used for" text, from an attributed source.
    let usesText: String
    /// Common side effects, if known (informational, disclaimed). May be empty.
    let sideEffects: [String]
    /// Therapeutic class (e.g. "ANTI INFECTIVES"), if known.
    let therapeuticClass: String?
    /// Human-readable attribution of where the text came from.
    let sourceAttribution: String
    /// True for the bundled illustrative/derived dataset; surfaced in the UI.
    let isSampleData: Bool
}

/// Abstracts the source of medicine knowledge. Implementations must only ever
/// return text from an authoritative source — never synthesised facts.
protocol KnowledgeProvider: Sendable {
    /// Looks up uses for an active ingredient. Returns nil when nothing is known
    /// (the UI then says so honestly rather than guessing).
    func uses(forSalt salt: String) async -> MedicineKnowledge?
}
