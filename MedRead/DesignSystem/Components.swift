//
//  Components.swift
//  MedRead
//
//  Small shared building blocks layered on top of native SwiftUI controls.
//  We do NOT re-skin standard controls; these are thin conveniences that keep
//  large tap targets, rounded type, and accessible spacing consistent.
//

import SwiftUI

/// A large, high-contrast primary action button. Built on a plain Button so it
/// keeps native accessibility behaviour; only sizing/typography is customised.
struct PrimaryButtonStyle: ButtonStyle {
    var tint: Color = AppColor.accent

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.appButton)
            .frame(maxWidth: .infinity, minHeight: Spacing.minTapTarget)
            .padding(.horizontal, Spacing.md)
            .background(tint, in: RoundedRectangle(cornerRadius: Spacing.cardRadius, style: .continuous))
            .foregroundStyle(.white)
            .opacity(configuration.isPressed ? 0.85 : 1.0)
            .contentShape(RoundedRectangle(cornerRadius: Spacing.cardRadius, style: .continuous))
    }
}

extension View {
    /// Wrap content in a standard rounded card surface.
    func cardSurface() -> some View {
        self
            .padding(Spacing.md)
            .background(AppColor.card, in: RoundedRectangle(cornerRadius: Spacing.cardRadius, style: .continuous))
    }
}

/// Persistent, always-visible disclaimer required on every screen that shows
/// medical text. Wording is deliberately plain and is localized via AppSettings.
struct DisclaimerBanner: View {
    @Environment(AppSettings.self) private var settings

    var body: some View {
        HStack(alignment: .top, spacing: Spacing.sm) {
            Image(systemName: "info.circle.fill")
                .foregroundStyle(AppColor.caution)
                .accessibilityHidden(true)
            Text(settings.t("not_medical_advice_disclaimer"))
                .font(.appCaption)
                .foregroundStyle(AppColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppColor.card, in: RoundedRectangle(cornerRadius: Spacing.cardRadius, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}
