//
//  OnboardingView.swift
//  MedRead
//
//  Short, fully-accessible first-run flow. The first and most important choice
//  is language, presented as large native buttons in each language's own script
//  so users recognise their own. Speaks a welcome in the chosen language.
//

import SwiftUI

struct OnboardingView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(SpeechManager.self) private var speech

    var body: some View {
        @Bindable var settings = settings
        ScrollView {
            VStack(spacing: Spacing.xl) {
                VStack(spacing: Spacing.md) {
                    Image(systemName: "pills.circle.fill")
                        .font(.system(size: 80))
                        .foregroundStyle(AppColor.brand)
                        .accessibilityHidden(true)
                    Text(settings.t("welcome_title"))
                        .font(.appLargeTitle)
                        .multilineTextAlignment(.center)
                        .accessibilityAddTraits(.isHeader)
                    Text(settings.t("welcome_subtitle"))
                        .font(.appBody)
                        .foregroundStyle(AppColor.textSecondary)
                        .multilineTextAlignment(.center)
                }

                VStack(alignment: .leading, spacing: Spacing.md) {
                    Text(settings.t("choose_language"))
                        .font(.appTitle)
                        .accessibilityAddTraits(.isHeader)
                    ForEach(AppLanguage.allCases) { language in
                        languageButton(language)
                    }
                }

                privacyNote

                Button {
                    settings.hasOnboarded = true
                } label: {
                    Text(settings.t("get_started"))
                }
                .buttonStyle(PrimaryButtonStyle())
            }
            .padding(Spacing.screen)
        }
        .background(AppColor.background.ignoresSafeArea())
    }

    private func languageButton(_ language: AppLanguage) -> some View {
        let isSelected = settings.language == language
        return Button {
            settings.language = language
            Haptics.selection()
            // Speak a short welcome so the user hears their language immediately.
            speech.speak(settings.t("welcome_spoken"), language: language, rate: settings.speechRate)
        } label: {
            HStack {
                Text(language.nativeName)
                    .font(.appButton)
                Spacer()
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.white)
                }
            }
            .frame(maxWidth: .infinity, minHeight: Spacing.minTapTarget)
            .padding(.horizontal, Spacing.md)
            .background(isSelected ? AppColor.brand : AppColor.card,
                        in: RoundedRectangle(cornerRadius: Spacing.cardRadius, style: .continuous))
            .foregroundStyle(isSelected ? .white : AppColor.textPrimary)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(language.nativeName)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }

    private var privacyNote: some View {
        HStack(alignment: .top, spacing: Spacing.sm) {
            Image(systemName: "lock.shield.fill")
                .foregroundStyle(AppColor.success)
                .accessibilityHidden(true)
            Text(settings.t("privacy_note"))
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
