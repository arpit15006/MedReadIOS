//
//  MedicineDetailView.swift
//  MedRead
//
//  Detail for a saved medicine: read aloud, see uses (+ disclaimer), manage
//  reminders, edit, and delete.
//

import SwiftUI
import SwiftData

struct MedicineDetailView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(Services.self) private var services
    @Environment(SpeechManager.self) private var speech
    @Environment(NotificationManager.self) private var notifications
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @Bindable var medicine: Medicine

    @State private var knowledge: MedicineKnowledge?
    @State private var isLoadingKnowledge = false
    @State private var showEdit = false
    @State private var showAddReminder = false
    @State private var editingReminder: Reminder?
    @State private var showDeleteConfirm = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.md) {
                header
                detailFields
                remindersSection
                usesSection
                DisclaimerBanner()
                deleteButton
            }
            .padding(Spacing.screen)
        }
        .background(AppColor.background.ignoresSafeArea())
        .navigationTitle(medicine.brandName)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(settings.t("edit")) { showEdit = true }
            }
        }
        .sheet(isPresented: $showEdit) {
            NavigationStack { MedicineEditView(medicine: medicine) }
        }
        .sheet(isPresented: $showAddReminder) {
            NavigationStack { ReminderEditView(medicine: medicine, reminder: nil) }
        }
        .sheet(item: $editingReminder) { reminder in
            NavigationStack { ReminderEditView(medicine: medicine, reminder: reminder) }
        }
        .confirmationDialog(settings.t("delete_confirm"), isPresented: $showDeleteConfirm, titleVisibility: .visible) {
            Button(settings.t("delete"), role: .destructive) { deleteMedicine() }
            Button(settings.t("cancel"), role: .cancel) {}
        }
        .task(id: medicine.salt) { await loadKnowledge() }
    }

    // MARK: - Sections

    private var header: some View {
        Button {
            speech.speak(spokenSummary(), language: settings.language, rate: settings.speechRate)
        } label: {
            Label(settings.t("read_aloud"), systemImage: "speaker.wave.2.fill")
        }
        .buttonStyle(PrimaryButtonStyle(tint: AppColor.brand))
        .accessibilityHint(settings.t("a11y_read_aloud_hint"))
    }

    @ViewBuilder
    private var detailFields: some View {
        if !medicine.salt.isEmpty {
            FieldRow(labelKey: "field_salt", value: medicine.salt)
        }
        if !medicine.strength.isEmpty {
            FieldRow(labelKey: "field_strength", value: medicine.strength)
        }
        if let expiry = medicine.expiry {
            let dateStr = expiry.formatted(.dateTime.month(.wide).year().locale(settings.language.locale))
            FieldRow(labelKey: medicine.isExpired ? "field_expired" : "field_expiry",
                     value: dateStr, isDanger: medicine.isExpired)
        }
        if let manufacturer = medicine.manufacturer, !manufacturer.isEmpty {
            FieldRow(labelKey: "field_manufacturer", value: manufacturer)
        }
    }

    private var remindersSection: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text(settings.t("reminders_title"))
                .font(.appTitle)
                .accessibilityAddTraits(.isHeader)

            if medicine.reminders.isEmpty {
                Text(settings.t("no_reminders"))
                    .font(.appBody)
                    .foregroundStyle(AppColor.textSecondary)
            } else {
                ForEach(medicine.reminders.sorted(by: { $0.createdAt < $1.createdAt })) { reminder in
                    ReminderSummaryRow(reminder: reminder) { editingReminder = reminder }
                }
            }

            Button {
                showAddReminder = true
            } label: {
                Label(settings.t("add_reminder"), systemImage: "bell.badge.fill")
            }
            .buttonStyle(PrimaryButtonStyle())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }

    @ViewBuilder
    private var usesSection: some View {
        if isLoadingKnowledge {
            HStack(spacing: Spacing.sm) {
                ProgressView()
                Text(settings.t("uses_title")).font(.appBody)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardSurface()
        } else if let knowledge {
            KnowledgeView(knowledge: knowledge)
        } else {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                Text(settings.t("uses_title")).font(.appTitle).accessibilityAddTraits(.isHeader)
                Text(settings.t("uses_unknown")).font(.appBody).foregroundStyle(AppColor.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardSurface()
        }
    }

    private var deleteButton: some View {
        Button(role: .destructive) {
            showDeleteConfirm = true
        } label: {
            Label(settings.t("delete_medicine"), systemImage: "trash.fill")
        }
        .buttonStyle(.bordered)
        .controlSize(.large)
    }

    // MARK: - Logic

    private func spokenSummary() -> [String] {
        var phrases = [settings.t("speak_name", medicine.brandName)]
        if !medicine.strength.isEmpty { phrases.append(settings.t("speak_strength", medicine.strength)) }
        if let knowledge { phrases.append(knowledge.usesText) }
        return phrases
    }

    private func loadKnowledge() async {
        guard !medicine.salt.isEmpty else { knowledge = nil; return }
        isLoadingKnowledge = true
        knowledge = await services.knowledge.uses(forSalt: medicine.salt)
        isLoadingKnowledge = false
    }

    private func deleteMedicine() {
        for reminder in medicine.reminders {
            let id = reminder.id
            Task { await notifications.cancel(reminderID: id) }
        }
        modelContext.delete(medicine)
        try? modelContext.save()
        Haptics.warning()
        dismiss()
    }
}

/// A compact summary of a reminder with quick edit + active toggle.
private struct ReminderSummaryRow: View {
    @Environment(AppSettings.self) private var settings
    @Environment(NotificationManager.self) private var notifications
    @Environment(\.modelContext) private var modelContext
    @Bindable var reminder: Reminder
    let onEdit: () -> Void

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text(reminder.times.map(\.displayString).joined(separator: ", "))
                    .font(.appBody)
                Text(frequencyText)
                    .font(.appCaption)
                    .foregroundStyle(AppColor.textSecondary)
            }
            Spacer()
            Toggle("", isOn: Binding(
                get: { reminder.isActive },
                set: { newValue in
                    reminder.isActive = newValue
                    try? modelContext.save()
                    let r = reminder
                    let name = reminder.medicine?.brandName ?? ""
                    let strength = reminder.medicine?.strength ?? ""
                    Task {
                        if newValue {
                            await notifications.schedule(reminder: r, medicineName: name, strength: strength)
                        } else {
                            await notifications.cancel(reminderID: r.id)
                        }
                    }
                }
            ))
            .labelsHidden()
            .accessibilityLabel(settings.t("reminder_active"))
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: onEdit)
        .padding(.vertical, Spacing.xs)
        .accessibilityElement(children: .combine)
        .accessibilityHint(settings.t("a11y_edit_reminder_hint"))
    }

    private var frequencyText: String {
        switch reminder.frequency {
        case .daily: settings.t("frequency_daily")
        case .specificDays:
            reminder.weekdays.sorted()
                .map { Calendar.current.shortWeekdaySymbols[($0 - 1) % 7] }
                .joined(separator: ", ")
        }
    }
}
