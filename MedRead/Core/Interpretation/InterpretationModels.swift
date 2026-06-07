//
//  InterpretationModels.swift
//  MedRead
//
//  Value types produced by the interpretation engine. Everything here is pure
//  and Sendable so the engine can run off the main actor and be unit-tested in
//  isolation from Vision / camera / UI.
//

import Foundation

/// A single interpreted field with a confidence score and an honesty flag.
///
/// `isReliable` is the load-bearing property: the UI must announce unreliable
/// safety-critical fields (strength, expiry) as *uncertain* rather than stating
/// them as fact. A wrong dose said confidently is a defect; "I couldn't read the
/// strength reliably" is acceptable.
nonisolated struct InterpretedField<Value: Sendable>: Sendable {
    let value: Value
    let confidence: Double      // 0.0 ... 1.0
    let isReliable: Bool

    init(value: Value, confidence: Double) {
        self.value = value
        self.confidence = min(max(confidence, 0), 1)
        self.isReliable = self.confidence >= InterpretationThresholds.reliable
    }
}

/// Tunable confidence thresholds, kept in one place for testing.
nonisolated enum InterpretationThresholds {
    /// At/above this, a field is presented as fact.
    static let reliable = 0.80
    /// Minimum fuzzy similarity to accept a brand-name dictionary match at all.
    static let nameMatchFloor = 0.62
    /// At/above this fuzzy similarity, a name match is considered reliable.
    static let nameMatchReliable = 0.84
}

/// The structured, confidence-scored result of interpreting OCR output.
nonisolated struct InterpretedMedicine: Sendable {
    var name: InterpretedField<String>?
    var strength: InterpretedField<String>?
    var expiry: InterpretedField<Date>?
    var batch: InterpretedField<String>?
    var manufacturer: InterpretedField<String>?

    /// Active ingredient resolved from the brand→salt dictionary, if matched.
    var matchedSalt: String?
    /// The raw recognized lines, kept for the visual transcript and debugging.
    var rawLines: [String]

    init(rawLines: [String] = []) {
        self.rawLines = rawLines
    }

    /// True when at least the medicine name was recognised — the minimum useful
    /// result. Strength/expiry may still be flagged uncertain.
    var hasName: Bool { name != nil }
}
