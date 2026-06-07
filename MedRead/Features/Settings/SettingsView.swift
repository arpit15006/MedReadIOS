//
//  SettingsView.swift
//  MedRead
//
//  Language, speech rate, and text size — plus the standing privacy and
//  "not a medical device" statements (spec §12).
//

import SwiftUI

struct SettingsView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(SpeechManager.self) private var speech

    var body: some View {
        @Bindable var settings = settings
        NavigationStack {
            Form {
                Section(settings.t("settings_language")) {
                    Picker(settings.t("settings_language"), selection: $settings.language) {
                        ForEach(AppLanguage.allCases) { language in
                            Text(language.nativeName).tag(language)
                        }
                    }
                    .pickerStyle(.inline)
                }

                Section(settings.t("settings_speech")) {
                    VStack(alignment: .leading) {
                        Text(settings.t("speech_rate"))
                            .font(.appBody)
                        Slider(value: $settings.speechRate, in: 0...1, step: 0.05) {
                            Text(settings.t("speech_rate"))
                        } minimumValueLabel: {
                            Image(systemName: "tortoise.fill").accessibilityHidden(true)
                        } maximumValueLabel: {
                            Image(systemName: "hare.fill").accessibilityHidden(true)
                        }
                        .accessibilityValue("\(Int(settings.speechRate * 100)) percent")
                    }
                    Button {
                        speech.speak(settings.t("speech_sample"), language: settings.language, rate: settings.speechRate)
                    } label: {
                        Label(settings.t("test_voice"), systemImage: "speaker.wave.2.fill")
                    }
                }

                Section(settings.t("settings_textsize")) {
                    Picker(settings.t("settings_textsize"), selection: $settings.textSize) {
                        ForEach(AppSettings.TextSize.allCases) { size in
                            Text(settings.t(size.labelKey)).tag(size)
                        }
                    }
                    .pickerStyle(.inline)
                }

                Section(settings.t("settings_about")) {
                    infoRow(icon: "lock.shield.fill", color: AppColor.success, text: settings.t("privacy_note"))
                    infoRow(icon: "cross.case.fill", color: AppColor.caution, text: settings.t("not_medical_advice_disclaimer"))
                    infoRow(icon: "flask.fill", color: AppColor.caution, text: settings.t("sample_data_note"))
                }
            }
            .navigationTitle(settings.t("settings_title"))
            .background(AppColor.background.ignoresSafeArea())
        }
    }

    private func infoRow(icon: String, color: Color, text: String) -> some View {
        HStack(alignment: .top, spacing: Spacing.sm) {
            Image(systemName: icon).foregroundStyle(color).accessibilityHidden(true)
            Text(text).font(.appCaption).fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}
