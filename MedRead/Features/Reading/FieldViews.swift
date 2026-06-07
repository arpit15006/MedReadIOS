//
//  FieldViews.swift
//  MedRead
//
//  Small views for presenting an interpreted field with an honest confidence
//  indicator. Uncertain safety-critical fields are visibly and audibly flagged.
//

import SwiftUI

/// A labelled field row. When `isUncertain` is true it is marked as "not sure"
/// both visually (caution color + icon) and for VoiceOver.
struct FieldRow: View {
    @Environment(AppSettings.self) private var settings

    let labelKey: String
    let value: String
    var isUncertain: Bool = false
    var isDanger: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(settings.t(labelKey))
                .font(.appCaption)
                .foregroundStyle(AppColor.textSecondary)
            HStack(spacing: Spacing.sm) {
                Text(value)
                    .font(.appReading)
                    .foregroundStyle(valueColor)
                    .fixedSize(horizontal: false, vertical: true)
                if isUncertain {
                    Label(settings.t("confidence_uncertain"), systemImage: "questionmark.circle.fill")
                        .labelStyle(.iconOnly)
                        .foregroundStyle(AppColor.caution)
                }
            }
            if isUncertain {
                Text(settings.t("confidence_uncertain_note"))
                    .font(.appCaption)
                    .foregroundStyle(AppColor.caution)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Spacing.md)
        .background(AppColor.card, in: RoundedRectangle(cornerRadius: Spacing.cardRadius, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityText)
    }

    private var valueColor: Color {
        if isDanger { return AppColor.danger }
        if isUncertain { return AppColor.caution }
        return AppColor.textPrimary
    }

    private var accessibilityText: String {
        var text = "\(settings.t(labelKey)): \(value)"
        if isUncertain { text += ". \(settings.t("confidence_uncertain_note"))" }
        return text
    }
}
