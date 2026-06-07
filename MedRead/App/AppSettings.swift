//
//  AppSettings.swift
//  MedRead
//
//  App-wide user preferences (language, speech rate, text size, onboarding),
//  persisted in UserDefaults. Also acts as the localization source so the user
//  can pick their language *inside* the app regardless of the device language —
//  important for our users, whose phone may be set to a language they can't read.
//

import SwiftUI
import Observation

@MainActor
@Observable
final class AppSettings {
    /// In-app text-size emphasis on top of the system Dynamic Type setting.
    enum TextSize: String, CaseIterable, Identifiable, Sendable {
        case system, large, extraLarge
        var id: String { rawValue }
        /// Lower bound applied to Dynamic Type so text is never tiny.
        var minimumDynamicType: DynamicTypeSize {
            switch self {
            case .system: .xSmall
            case .large: .xLarge
            case .extraLarge: .accessibility2
            }
        }
        var labelKey: String { "textsize_\(rawValue)" }
    }

    private enum Keys {
        static let language = "settings.language"
        static let speechRate = "settings.speechRate"
        static let textSize = "settings.textSize"
        static let onboarded = "settings.hasOnboarded"
    }

    private let defaults: UserDefaults

    var language: AppLanguage {
        didSet {
            defaults.set(language.rawValue, forKey: Keys.language)
            refreshBundle()
        }
    }

    /// 0...1 normalized speech rate (mapped to AVSpeechUtterance range on use).
    var speechRate: Double {
        didSet { defaults.set(speechRate, forKey: Keys.speechRate) }
    }

    var textSize: TextSize {
        didSet { defaults.set(textSize.rawValue, forKey: Keys.textSize) }
    }

    var hasOnboarded: Bool {
        didSet { defaults.set(hasOnboarded, forKey: Keys.onboarded) }
    }

    /// Bundle for the currently-selected language; used for string lookup.
    private(set) var bundle: Bundle = .main

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.language = AppLanguage(rawValue: defaults.string(forKey: Keys.language) ?? "") ?? .english
        self.speechRate = defaults.object(forKey: Keys.speechRate) as? Double ?? 0.45
        self.textSize = TextSize(rawValue: defaults.string(forKey: Keys.textSize) ?? "") ?? .system
        self.hasOnboarded = defaults.bool(forKey: Keys.onboarded)
        refreshBundle()
    }

    private func refreshBundle() {
        if let path = Bundle.main.path(forResource: language.rawValue, ofType: "lproj"),
           let langBundle = Bundle(path: path) {
            bundle = langBundle
        } else {
            bundle = .main
        }
    }

    // MARK: - Localization

    /// Look up a localized string in the selected-language bundle.
    func t(_ key: String) -> String {
        bundle.localizedString(forKey: key, value: key, table: nil)
    }

    /// Localized string with format arguments.
    func t(_ key: String, _ args: CVarArg...) -> String {
        String(format: t(key), locale: language.locale, arguments: args)
    }
}
