//
//  KnowledgeView.swift
//  MedRead
//
//  Renders the medicine knowledge: what it's used for, therapeutic class, and
//  common side effects — always with source attribution, a "sample/derived
//  data" badge, and (via the caller) the persistent not-medical-advice
//  disclaimer. Shared by the reading result and the cabinet detail screens.
//

import SwiftUI

struct KnowledgeView: View {
    @Environment(AppSettings.self) private var settings
    let knowledge: MedicineKnowledge

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            // Uses
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text(settings.t("uses_title"))
                    .font(.appTitle)
                    .accessibilityAddTraits(.isHeader)
                Text(knowledge.usesText)
                    .font(.appBody)
                    .foregroundStyle(AppColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                if let tclass = knowledge.therapeuticClass {
                    Text(settings.t("therapeutic_class") + ": " + tclass.capitalized)
                        .font(.appCaption)
                        .foregroundStyle(AppColor.textSecondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)

            // Common side effects
            if !knowledge.sideEffects.isEmpty {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text(settings.t("side_effects_title"))
                        .font(.appTitle)
                        .accessibilityAddTraits(.isHeader)
                    ForEach(knowledge.sideEffects, id: \.self) { effect in
                        HStack(alignment: .top, spacing: Spacing.sm) {
                            Image(systemName: "circle.fill")
                                .font(.system(size: 6))
                                .foregroundStyle(AppColor.caution)
                                .accessibilityHidden(true)
                                .padding(.top, 7)
                            Text(effect)
                                .font(.appBody)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
                .accessibilityLabel(settings.t("side_effects_title") + ": " + knowledge.sideEffects.joined(separator: ", "))
            }

            // Attribution + sample/derived badge
            Text(settings.t("source_label") + " " + knowledge.sourceAttribution)
                .font(.appCaption)
                .foregroundStyle(AppColor.textSecondary)
            if knowledge.isSampleData {
                Label(settings.t("sample_data_badge"), systemImage: "flask.fill")
                    .font(.appCaption)
                    .foregroundStyle(AppColor.caution)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }
}
