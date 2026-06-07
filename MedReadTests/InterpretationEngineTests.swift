//
//  InterpretationEngineTests.swift
//  MedReadTests
//
//  Unit tests for the pure interpretation engine — the safety-critical core.
//  Covers strength/date parsing, EXP-vs-MFG discrimination, fuzzy name
//  matching, confidence honesty, and ambiguous input.
//

import Testing
import Foundation
@testable import MedRead

/// Deterministic in-memory dictionary so tests don't depend on the app bundle.
private struct TestDictionary: BrandDictionary {
    func entries() -> [BrandSaltEntry] {
        [
            BrandSaltEntry(brand: "Crocin", salt: "Paracetamol"),
            BrandSaltEntry(brand: "Dolo", salt: "Paracetamol"),
            BrandSaltEntry(brand: "Azithral", salt: "Azithromycin"),
            BrandSaltEntry(brand: "Telma", salt: "Telmisartan"),
        ]
    }
}

private func makeEngine() -> InterpretationEngine {
    InterpretationEngine(dictionary: TestDictionary())
}

private func month(_ date: Date) -> (year: Int, month: Int) {
    let c = Calendar(identifier: .gregorian).dateComponents([.year, .month], from: date)
    return (c.year!, c.month!)
}

// MARK: - Strength

@Test func parsesStrengthWithSpace() {
    let r = makeEngine().interpret(lines: ["Crocin", "500 mg"])
    #expect(r.strength?.value == "500 mg")
    #expect(r.strength?.isReliable == true)
}

@Test func parsesStrengthWithoutSpace() {
    let r = makeEngine().interpret(lines: ["Dolo 650mg"])
    #expect(r.strength?.value == "650 mg")
}

@Test func parsesVariousUnits() {
    #expect(makeEngine().interpret(lines: ["Syrup 10 ml"]).strength?.value == "10 ml")
    #expect(makeEngine().interpret(lines: ["Tab 5 mcg"]).strength?.value == "5 mcg")
    #expect(makeEngine().interpret(lines: ["Vit 100 IU"]).strength?.value == "100 IU")
}

@Test func noStrengthWhenAbsent() {
    #expect(makeEngine().interpret(lines: ["Crocin tablets"]).strength == nil)
}

// MARK: - Expiry vs manufacture date

@Test func parsesExpiryWithKeyword() {
    let r = makeEngine().interpret(lines: ["EXP 11/2026"])
    let m = month(r.expiry!.value)
    #expect(m.year == 2026 && m.month == 11)
    #expect(r.expiry?.isReliable == true)
}

@Test func parsesTwoDigitYear() {
    let r = makeEngine().interpret(lines: ["Exp. 06/27"])
    #expect(month(r.expiry!.value).year == 2027)
}

@Test func ignoresManufactureDateAsExpiry() {
    // Only an MFG date present → no reliable expiry should be asserted.
    let r = makeEngine().interpret(lines: ["MFG 06/2024"])
    #expect(r.expiry == nil)
}

@Test func prefersExpiryOverManufacture() {
    let r = makeEngine().interpret(lines: ["MFG 01/2024", "EXP 01/2026"])
    #expect(month(r.expiry!.value).year == 2026)
}

@Test func bareDateIsFlaggedUnreliable() {
    // A date with no EXP keyword is ambiguous — must NOT be asserted as fact.
    let r = makeEngine().interpret(lines: ["12/2027"])
    #expect(r.expiry != nil)
    #expect(r.expiry?.isReliable == false)
}

@Test func parsesMonthNameDate() {
    let r = makeEngine().interpret(lines: ["Use before JUN 2026"])
    let m = month(r.expiry!.value)
    #expect(m.year == 2026 && m.month == 6)
}

// MARK: - Batch

@Test func parsesBatchNumber() {
    let r = makeEngine().interpret(lines: ["B.No: AX1234"])
    #expect(r.batch?.value == "AX1234")
}

// MARK: - Manufacturer

@Test func parsesManufacturerLine() {
    let r = makeEngine().interpret(lines: ["Acme Pharma Ltd"])
    #expect(r.manufacturer?.value == "Acme Pharma Ltd")
}

// MARK: - Name fuzzy matching

@Test func matchesExactBrand() {
    let r = makeEngine().interpret(lines: ["Crocin", "500 mg"])
    #expect(r.name?.value == "Crocin")
    #expect(r.name?.isReliable == true)
    #expect(r.matchedSalt == "Paracetamol")
}

@Test func correctsOCRTypoInBrand() {
    // OCR misread: "Crocln" (l instead of i) should still resolve to Crocin.
    let r = makeEngine().interpret(lines: ["Crocln", "500 mg"])
    #expect(r.name?.value == "Crocin")
    #expect(r.matchedSalt == "Paracetamol")
}

@Test func unknownBrandFallsBackUnreliably() {
    // Not in dictionary → a guess is offered but flagged unreliable, no salt.
    let r = makeEngine().interpret(lines: ["Zzqwxmedicine", "10 mg"])
    #expect(r.name != nil)
    #expect(r.name?.isReliable == false)
    #expect(r.matchedSalt == nil)
}

@Test func ignoresEmptyLines() {
    let r = makeEngine().interpret(lines: ["", "  ", "Telma", "40 mg"])
    #expect(r.name?.value == "Telma")
    #expect(r.matchedSalt == "Telmisartan")
}

// MARK: - Full pack

// MARK: - Index behaviour (large-dictionary matching)

private struct MultiWordDictionary: BrandDictionary {
    func entries() -> [BrandSaltEntry] {
        [
            BrandSaltEntry(brand: "Dolo 650", salt: "Paracetamol"),
            BrandSaltEntry(brand: "Dolo 500", salt: "Paracetamol"),
            BrandSaltEntry(brand: "Shelcal 500", salt: "Calcium + Vitamin D3"),
            BrandSaltEntry(brand: "MysteryPill", salt: ""),   // composition unknown
        ]
    }
}

@Test func matchesSingleTokenOfMultiWordBrand() {
    // OCR often reads just "Dolo" off the strip — a specific token should still
    // resolve to the right medicine and salt.
    let engine = InterpretationEngine(dictionary: MultiWordDictionary())
    let r = engine.interpret(lines: ["Dolo", "650 mg"])
    #expect(r.name?.value.hasPrefix("Dolo") == true)
    #expect(r.matchedSalt == "Paracetamol")
}

@Test func matchesFullMultiWordLineExactly() {
    let engine = InterpretationEngine(dictionary: MultiWordDictionary())
    let r = engine.interpret(lines: ["Dolo 650"])
    #expect(r.name?.value == "Dolo 650")
    #expect(r.name?.isReliable == true)
}

@Test func emptySaltIsReportedAsNil() {
    // An entry whose composition couldn't be parsed matches by name but yields
    // no salt (so the uses lookup is skipped rather than guessing).
    let engine = InterpretationEngine(dictionary: MultiWordDictionary())
    let r = engine.interpret(lines: ["MysteryPill"])
    #expect(r.name?.value == "MysteryPill")
    #expect(r.matchedSalt == nil)
}

@Test func interpretsFullPack() {
    let lines = [
        "Azithral 500",
        "Azithromycin Tablets IP",
        "500 mg",
        "Mfg: 03/2025",
        "Exp: 03/2027",
        "B.No. T56789",
        "Cipla Ltd",
    ]
    let r = makeEngine().interpret(lines: lines)
    #expect(r.name?.value == "Azithral")
    #expect(r.matchedSalt == "Azithromycin")
    #expect(r.strength?.value == "500 mg")
    #expect(month(r.expiry!.value) == (2027, 3))
    #expect(r.batch?.value == "T56789")
    #expect(r.manufacturer?.value.contains("Cipla") == true)
}
