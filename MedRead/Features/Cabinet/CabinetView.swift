//
//  CabinetView.swift
//  MedRead
//
//  The medicine cabinet: list, search (typed or by voice), open, and delete.
//

import SwiftUI
import SwiftData

struct CabinetView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(NotificationManager.self) private var notifications
    @Environment(\.modelContext) private var modelContext

    @Query(sort: \Medicine.createdAt, order: .reverse) private var medicines: [Medicine]
    @State private var searchText = ""
    @State private var voice = VoiceSearchController()

    private var filtered: [Medicine] {
        guard !searchText.isEmpty else { return medicines }
        let q = searchText.lowercased()
        return medicines.filter {
            $0.brandName.lowercased().contains(q) || $0.salt.lowercased().contains(q)
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if medicines.isEmpty {
                    emptyState
                } else {
                    list
                }
            }
            .navigationTitle(settings.t("cabinet_title"))
            .background(AppColor.background.ignoresSafeArea())
            .searchable(text: $searchText, prompt: settings.t("search_prompt"))
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    voiceSearchButton
                }
            }
        }
    }

    private var list: some View {
        List {
            ForEach(filtered) { medicine in
                NavigationLink {
                    MedicineDetailView(medicine: medicine)
                } label: {
                    MedicineRow(medicine: medicine)
                }
            }
            .onDelete(perform: delete)
        }
        .listStyle(.insetGrouped)
    }

    private var emptyState: some View {
        VStack(spacing: Spacing.lg) {
            Image(systemName: "tray.fill")
                .font(.system(size: 64))
                .foregroundStyle(AppColor.textSecondary)
                .accessibilityHidden(true)
            Text(settings.t("cabinet_empty"))
                .font(.appTitle)
                .multilineTextAlignment(.center)
            Text(settings.t("cabinet_empty_hint"))
                .font(.appBody)
                .foregroundStyle(AppColor.textSecondary)
                .multilineTextAlignment(.center)
        }
        .padding(Spacing.screen)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var voiceSearchButton: some View {
        Button {
            Task {
                if voice.state == .listening {
                    voice.stop()
                } else {
                    await voice.start(language: settings.language)
                }
            }
        } label: {
            Image(systemName: voice.state == .listening ? "mic.fill" : "mic")
                .foregroundStyle(voice.state == .listening ? AppColor.danger : AppColor.brand)
        }
        .accessibilityLabel(settings.t("voice_search"))
        .accessibilityValue(voice.state == .listening ? settings.t("listening") : "")
        .onChange(of: voice.transcript) { _, newValue in
            searchText = newValue
        }
    }

    private func delete(at offsets: IndexSet) {
        let toDelete = offsets.map { filtered[$0] }
        for medicine in toDelete {
            for reminder in medicine.reminders {
                let id = reminder.id
                Task { await notifications.cancel(reminderID: id) }
            }
            modelContext.delete(medicine)
        }
        try? modelContext.save()
        Haptics.warning()
    }
}

/// One row in the cabinet list.
private struct MedicineRow: View {
    @Environment(AppSettings.self) private var settings
    let medicine: Medicine

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(medicine.brandName)
                .font(.appTitle)
                .foregroundStyle(AppColor.textPrimary)
            if !medicine.strength.isEmpty || !medicine.salt.isEmpty {
                Text([medicine.salt, medicine.strength].filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.appCaption)
                    .foregroundStyle(AppColor.textSecondary)
            }
            if medicine.isExpired {
                Label(settings.t("expired_badge"), systemImage: "exclamationmark.triangle.fill")
                    .font(.appCaption)
                    .foregroundStyle(AppColor.danger)
            }
        }
        .padding(.vertical, Spacing.xs)
        .accessibilityElement(children: .combine)
    }
}
