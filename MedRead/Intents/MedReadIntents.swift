//
//  MedReadIntents.swift
//  MedRead
//
//  App Intents exposing core actions to Siri and Shortcuts (spec F-15):
//   • ScanMedicineIntent  — "Scan a medicine with MedRead"
//   • AddReminderIntent   — "Add a medication reminder in MedRead"
//
//  These let users who can't navigate the UI drive the app entirely by voice.
//

import AppIntents
import SwiftData
import Foundation

/// Opens the app on the reading screen and begins a scan.
struct ScanMedicineIntent: AppIntent {
    static let title: LocalizedStringResource = "Scan a Medicine"
    static let description = IntentDescription("Open MedRead and start reading a medicine label aloud.")
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        NotificationCenter.default.post(name: AppState.startScanNotification, object: nil)
        return .result()
    }
}

/// Creates (or reuses) a medicine and adds a daily reminder at a given time.
struct AddReminderIntent: AppIntent {
    static let title: LocalizedStringResource = "Add Medication Reminder"
    static let description = IntentDescription("Create a daily reminder for one of your medicines.")

    @Parameter(title: "Medicine name", requestValueDialog: "Which medicine is the reminder for?")
    var medicineName: String

    @Parameter(title: "Hour (0–23)", default: 9, inclusiveRange: (0, 23))
    var hour: Int

    @Parameter(title: "Minute (0–59)", default: 0, inclusiveRange: (0, 59))
    var minute: Int

    static var parameterSummary: some ParameterSummary {
        Summary("Remind me to take \(\.$medicineName) at \(\.$hour):\(\.$minute)")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let container = PersistenceController.makeContainer()
        let context = container.mainContext

        // Find an existing medicine by (case-insensitive) brand name, else create one.
        let target = medicineName.trimmingCharacters(in: .whitespacesAndNewlines)
        let descriptor = FetchDescriptor<Medicine>()
        let all = (try? context.fetch(descriptor)) ?? []
        let medicine: Medicine
        if let match = all.first(where: { $0.brandName.caseInsensitiveCompare(target) == .orderedSame }) {
            medicine = match
        } else {
            medicine = Medicine(brandName: target)
            context.insert(medicine)
        }

        let reminder = Reminder(
            times: [TimeOfDay(hour: hour, minute: minute)],
            frequency: .daily
        )
        reminder.medicine = medicine
        context.insert(reminder)
        try? context.save()

        let manager = NotificationManager()
        manager.configure()
        _ = await manager.requestAuthorization()
        await manager.schedule(reminder: reminder, medicineName: medicine.brandName, strength: medicine.strength)

        let time = TimeOfDay(hour: hour, minute: minute).displayString
        return .result(dialog: "Okay, I'll remind you to take \(medicine.brandName) every day at \(time).")
    }
}

/// Registers the shortcuts so they appear in the Shortcuts app and Siri.
struct MedReadShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: ScanMedicineIntent(),
            phrases: [
                "Scan a medicine with \(.applicationName)",
                "Read a medicine with \(.applicationName)",
            ],
            shortTitle: "Scan Medicine",
            systemImageName: "text.viewfinder"
        )
        AppShortcut(
            intent: AddReminderIntent(),
            phrases: [
                "Add a medication reminder in \(.applicationName)",
                "Remind me to take medicine with \(.applicationName)",
            ],
            shortTitle: "Add Reminder",
            systemImageName: "bell.badge"
        )
    }
}
