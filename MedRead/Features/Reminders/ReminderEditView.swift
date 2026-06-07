//
//  ReminderEditView.swift
//  MedRead
//
//  Create or edit a recurring reminder for a medicine, then schedule the
//  actionable local notifications. Used from the reading result and the cabinet.
//

import SwiftUI
import SwiftData

struct ReminderEditView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(NotificationManager.self) private var notifications
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    let medicine: Medicine
    /// nil → creating a new reminder.
    let reminder: Reminder?

    @State private var times: [Date]
    @State private var frequency: ReminderFrequency
    @State private var weekdays: Set<Int>
    @State private var isCritical: Bool
    @State private var isActive: Bool

    init(medicine: Medicine, reminder: Reminder?) {
        self.medicine = medicine
        self.reminder = reminder
        let cal = Calendar.current
        if let reminder {
            _times = State(initialValue: reminder.times.map { t in
                cal.date(from: DateComponents(hour: t.hour, minute: t.minute)) ?? Date()
            })
            _frequency = State(initialValue: reminder.frequency)
            _weekdays = State(initialValue: Set(reminder.weekdays))
            _isCritical = State(initialValue: reminder.isCritical)
            _isActive = State(initialValue: reminder.isActive)
        } else {
            _times = State(initialValue: [cal.date(from: DateComponents(hour: 9, minute: 0)) ?? Date()])
            _frequency = State(initialValue: .daily)
            _weekdays = State(initialValue: [])
            _isCritical = State(initialValue: false)
            _isActive = State(initialValue: true)
        }
    }

    var body: some View {
        Form {
            Section(settings.t("reminder_times")) {
                ForEach(times.indices, id: \.self) { index in
                    DatePicker(
                        settings.t("reminder_time"),
                        selection: Binding(
                            get: { times[index] },
                            set: { times[index] = $0 }
                        ),
                        displayedComponents: .hourAndMinute
                    )
                    .font(.appBody)
                }
                .onDelete { times.remove(atOffsets: $0) }

                Button {
                    times.append(Date())
                } label: {
                    Label(settings.t("add_time"), systemImage: "plus.circle.fill")
                }
            }

            Section(settings.t("reminder_frequency")) {
                Picker(settings.t("reminder_frequency"), selection: $frequency) {
                    Text(settings.t("frequency_daily")).tag(ReminderFrequency.daily)
                    Text(settings.t("frequency_specific")).tag(ReminderFrequency.specificDays)
                }
                .pickerStyle(.segmented)

                if frequency == .specificDays {
                    weekdayPicker
                }
            }

            Section {
                Toggle(settings.t("reminder_active"), isOn: $isActive)
                Toggle(settings.t("reminder_critical"), isOn: $isCritical)
            } footer: {
                Text(settings.t("reminder_critical_note"))
            }
        }
        .navigationTitle(settings.t(reminder == nil ? "new_reminder" : "edit_reminder"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button(settings.t("cancel")) { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button(settings.t("save")) { Task { await save() } }
                    .disabled(times.isEmpty)
            }
        }
    }

    private var weekdayPicker: some View {
        HStack(spacing: Spacing.xs) {
            ForEach(1...7, id: \.self) { day in
                let isOn = weekdays.contains(day)
                Button {
                    if isOn { weekdays.remove(day) } else { weekdays.insert(day) }
                } label: {
                    Text(weekdaySymbol(day))
                        .font(.appButton)
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .background(isOn ? AppColor.brand : AppColor.card,
                                    in: RoundedRectangle(cornerRadius: 12))
                        .foregroundStyle(isOn ? .white : AppColor.textPrimary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(weekdayName(day))
                .accessibilityValue(isOn ? settings.t("selected") : settings.t("not_selected"))
                .accessibilityAddTraits(isOn ? [.isSelected] : [])
            }
        }
    }

    private func weekdaySymbol(_ day: Int) -> String {
        Calendar.current.veryShortWeekdaySymbols[(day - 1) % 7]
    }
    private func weekdayName(_ day: Int) -> String {
        Calendar.current.weekdaySymbols[(day - 1) % 7]
    }

    private func save() async {
        let cal = Calendar.current
        let timeOfDays = times.map { date -> TimeOfDay in
            let c = cal.dateComponents([.hour, .minute], from: date)
            return TimeOfDay(hour: c.hour ?? 0, minute: c.minute ?? 0)
        }

        let target: Reminder
        if let reminder {
            target = reminder
        } else {
            target = Reminder()
            target.medicine = medicine
            modelContext.insert(target)
        }
        target.times = timeOfDays
        target.frequency = frequency
        target.weekdays = frequency == .specificDays ? Array(weekdays).sorted() : []
        target.isCritical = isCritical
        target.isActive = isActive
        try? modelContext.save()

        if notifications.authorizationStatus == .notDetermined {
            _ = await notifications.requestAuthorization()
        }
        await notifications.schedule(reminder: target, medicineName: medicine.brandName, strength: medicine.strength)

        Haptics.success()
        dismiss()
    }
}
