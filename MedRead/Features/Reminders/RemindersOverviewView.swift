//
//  RemindersOverviewView.swift
//  MedRead
//
//  A single place to see every reminder across all medicines. Tapping a
//  reminder opens its medicine for editing.
//

import SwiftUI
import SwiftData

struct RemindersOverviewView: View {
    @Environment(AppSettings.self) private var settings
    @Query(sort: \Reminder.createdAt) private var reminders: [Reminder]

    var body: some View {
        NavigationStack {
            Group {
                if reminders.isEmpty {
                    emptyState
                } else {
                    List {
                        ForEach(reminders) { reminder in
                            if let medicine = reminder.medicine {
                                NavigationLink {
                                    MedicineDetailView(medicine: medicine)
                                } label: {
                                    row(reminder: reminder, medicine: medicine)
                                }
                            }
                        }
                    }
                    .listStyle(.insetGrouped)
                }
            }
            .navigationTitle(settings.t("reminders_tab"))
            .background(AppColor.background.ignoresSafeArea())
        }
    }

    private func row(reminder: Reminder, medicine: Medicine) -> some View {
        HStack(spacing: Spacing.md) {
            Image(systemName: reminder.isActive ? "bell.fill" : "bell.slash.fill")
                .foregroundStyle(reminder.isActive ? AppColor.brand : AppColor.textSecondary)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text(medicine.brandName).font(.appTitle)
                Text(reminder.times.map(\.displayString).joined(separator: ", "))
                    .font(.appCaption).foregroundStyle(AppColor.textSecondary)
            }
        }
        .padding(.vertical, Spacing.xs)
        .accessibilityElement(children: .combine)
        .accessibilityValue(reminder.isActive ? settings.t("reminder_active") : settings.t("reminder_inactive"))
    }

    private var emptyState: some View {
        VStack(spacing: Spacing.lg) {
            Image(systemName: "bell.badge")
                .font(.system(size: 64))
                .foregroundStyle(AppColor.textSecondary)
                .accessibilityHidden(true)
            Text(settings.t("no_reminders_yet"))
                .font(.appTitle).multilineTextAlignment(.center)
            Text(settings.t("no_reminders_hint"))
                .font(.appBody).foregroundStyle(AppColor.textSecondary).multilineTextAlignment(.center)
        }
        .padding(Spacing.screen)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
