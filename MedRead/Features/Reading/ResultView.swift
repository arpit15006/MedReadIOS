//
//  ResultView.swift
//  MedRead
//
//  Shows a finished reading: the interpreted fields (with honest confidence
//  flags), the "what is it used for" knowledge with attribution + a persistent
//  disclaimer, and actions to repeat, save to the cabinet, or scan again.
//

import SwiftUI
import SwiftData

struct ResultView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(\.modelContext) private var modelContext

    let vm: ReadingViewModel

    @State private var savedMedicine: Medicine?
    @State private var showReminderSheet = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.md) {
                if let interpreted = vm.interpreted {
                    fields(for: interpreted)
                    usesSection
                    DisclaimerBanner()
                    actions
                }
            }
            .padding(Spacing.screen)
        }
        .background(AppColor.background.ignoresSafeArea())
        .sheet(isPresented: $showReminderSheet) {
            if let savedMedicine {
                NavigationStack {
                    ReminderEditView(medicine: savedMedicine, reminder: nil)
                }
            }
        }
    }

    // MARK: - Fields

    @ViewBuilder
    private func fields(for interpreted: InterpretedMedicine) -> some View {
        // Name (header).
        if let name = interpreted.name {
            FieldRow(labelKey: "field_name", value: name.value, isUncertain: !name.isReliable)
                .accessibilityAddTraits(.isHeader)
        } else {
            FieldRow(labelKey: "field_name", value: settings.t("field_name_unknown"), isUncertain: true)
        }

        if let strength = interpreted.strength {
            FieldRow(labelKey: "field_strength", value: strength.value, isUncertain: !strength.isReliable)
        }

        if let expiry = interpreted.expiry {
            let dateStr = expiry.value.formatted(.dateTime.month(.wide).year().locale(settings.language.locale))
            let expired = expiry.value < Calendar.current.startOfDay(for: .now)
            FieldRow(
                labelKey: expired ? "field_expired" : "field_expiry",
                value: dateStr,
                isUncertain: !expired && !expiry.isReliable,
                isDanger: expired
            )
        }

        if let batch = interpreted.batch {
            FieldRow(labelKey: "field_batch", value: batch.value)
        }
        if let manufacturer = interpreted.manufacturer {
            FieldRow(labelKey: "field_manufacturer", value: manufacturer.value)
        }
    }

    // MARK: - Uses

    @ViewBuilder
    private var usesSection: some View {
        if vm.isLoadingKnowledge {
            HStack(spacing: Spacing.sm) {
                ProgressView()
                Text(settings.t("uses_title")).font(.appBody)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardSurface()
        } else if let knowledge = vm.knowledge {
            KnowledgeView(knowledge: knowledge)
        } else {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                Text(settings.t("uses_title")).font(.appTitle).accessibilityAddTraits(.isHeader)
                Text(settings.t("uses_unknown"))
                    .font(.appBody)
                    .foregroundStyle(AppColor.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardSurface()
        }
    }

    // MARK: - Actions

    @ViewBuilder
    private var actions: some View {
        VStack(spacing: Spacing.md) {
            Button {
                vm.repeatReading()
            } label: {
                Label(settings.t("repeat_reading"), systemImage: "speaker.wave.2.fill")
            }
            .buttonStyle(PrimaryButtonStyle(tint: AppColor.brand))

            if savedMedicine == nil {
                Button {
                    save()
                } label: {
                    Label(settings.t("save_to_cabinet"), systemImage: "tray.and.arrow.down.fill")
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(vm.interpreted?.name == nil)
            } else {
                Label(settings.t("saved_confirmation"), systemImage: "checkmark.circle.fill")
                    .font(.appButton)
                    .foregroundStyle(AppColor.success)
                    .frame(maxWidth: .infinity, minHeight: Spacing.minTapTarget)
                    .accessibilityAddTraits(.isStaticText)

                Button {
                    showReminderSheet = true
                } label: {
                    Label(settings.t("set_a_reminder"), systemImage: "bell.fill")
                }
                .buttonStyle(PrimaryButtonStyle(tint: AppColor.brand))
            }

            Button {
                vm.reset()
            } label: {
                Label(settings.t("scan_again"), systemImage: "camera.fill")
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
        }
    }

    private func save() {
        guard let medicine = vm.makeMedicineForSaving() else { return }
        modelContext.insert(medicine)
        try? modelContext.save()
        savedMedicine = medicine
        Haptics.success()
        UIAccessibility.post(notification: .announcement, argument: settings.t("saved_confirmation"))
    }
}
