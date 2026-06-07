//
//  Models.swift
//  MedRead
//
//  SwiftData models for the Launch Slice. Everything here is stored locally on
//  device only (Tier 1 — never transmitted). No images and no identity are
//  persisted; only the medicine facts the user chooses to save.
//
//  Deferred features (adherence history, inventory decrement, profiles sync,
//  caregiver) will extend these models — the shapes below leave room for that
//  (e.g. `dosesRemaining`, `isCritical`, the `Profile` entity) without building
//  the behaviour now.
//

import Foundation
import SwiftData

/// Dosage form of a medicine. Drives the spoken/visual wording.
enum MedicineForm: String, Codable, CaseIterable, Sendable {
    case tablet, capsule, syrup, injection, drops, cream, inhaler, other

    var displayKey: String { "form_\(rawValue)" }
}

/// A time of day for a reminder, independent of any calendar date.
struct TimeOfDay: Codable, Hashable, Sendable {
    var hour: Int
    var minute: Int

    var displayString: String {
        var comps = DateComponents()
        comps.hour = hour
        comps.minute = minute
        let date = Calendar.current.date(from: comps) ?? Date()
        return date.formatted(date: .omitted, time: .shortened)
    }
}

/// How often a reminder repeats.
enum ReminderFrequency: String, Codable, CaseIterable, Sendable {
    case daily
    case specificDays
}

/// A person whose medicines are being managed. The Launch Slice uses a single
/// primary profile; the entity exists so multi-profile (caregiver) support can
/// be added later without a migration.
@Model
final class Profile {
    var id: UUID
    var name: String
    var isPrimary: Bool
    var createdAt: Date

    init(id: UUID = UUID(), name: String, isPrimary: Bool = true, createdAt: Date = .now) {
        self.id = id
        self.name = name
        self.isPrimary = isPrimary
        self.createdAt = createdAt
    }
}

/// A saved medicine in the user's cabinet.
@Model
final class Medicine {
    var id: UUID
    var brandName: String
    var salt: String
    var strength: String
    var formRaw: String
    var expiry: Date?
    var manufacturer: String?
    var batch: String?
    var barcode: String?
    var dosesRemaining: Int?
    var notes: String?
    var createdAt: Date

    /// Reminders attached to this medicine. Deleting the medicine removes them.
    @Relationship(deleteRule: .cascade, inverse: \Reminder.medicine)
    var reminders: [Reminder]

    init(
        id: UUID = UUID(),
        brandName: String,
        salt: String = "",
        strength: String = "",
        form: MedicineForm = .tablet,
        expiry: Date? = nil,
        manufacturer: String? = nil,
        batch: String? = nil,
        barcode: String? = nil,
        dosesRemaining: Int? = nil,
        notes: String? = nil,
        createdAt: Date = .now
    ) {
        self.id = id
        self.brandName = brandName
        self.salt = salt
        self.strength = strength
        self.formRaw = form.rawValue
        self.expiry = expiry
        self.manufacturer = manufacturer
        self.batch = batch
        self.barcode = barcode
        self.dosesRemaining = dosesRemaining
        self.notes = notes
        self.createdAt = createdAt
        self.reminders = []
    }

    var form: MedicineForm {
        get { MedicineForm(rawValue: formRaw) ?? .other }
        set { formRaw = newValue.rawValue }
    }

    /// True when an expiry date is set and already in the past.
    var isExpired: Bool {
        guard let expiry else { return false }
        return expiry < Calendar.current.startOfDay(for: .now)
    }
}

/// A recurring reminder to take a medicine.
@Model
final class Reminder {
    var id: UUID
    /// Times of day this reminder fires (encoded value type array).
    var times: [TimeOfDay]
    var frequencyRaw: String
    /// Weekdays (1 = Sunday ... 7 = Saturday) used when `frequency == .specificDays`.
    var weekdays: [Int]
    var isActive: Bool
    /// Marks a dose important enough to (later) alert a caregiver if missed.
    var isCritical: Bool
    var createdAt: Date

    var medicine: Medicine?

    init(
        id: UUID = UUID(),
        times: [TimeOfDay] = [TimeOfDay(hour: 9, minute: 0)],
        frequency: ReminderFrequency = .daily,
        weekdays: [Int] = [],
        isActive: Bool = true,
        isCritical: Bool = false,
        createdAt: Date = .now
    ) {
        self.id = id
        self.times = times
        self.frequencyRaw = frequency.rawValue
        self.weekdays = weekdays
        self.isActive = isActive
        self.isCritical = isCritical
        self.createdAt = createdAt
    }

    var frequency: ReminderFrequency {
        get { ReminderFrequency(rawValue: frequencyRaw) ?? .daily }
        set { frequencyRaw = newValue.rawValue }
    }
}
