//
//  AppLanguage.swift
//  MedRead
//
//  The languages MedRead supports in the Launch Slice: English, Hindi, Gujarati.
//  Each maps to a locale used both for on-screen localization and for choosing
//  a speech-synthesis voice.
//

import Foundation

enum AppLanguage: String, CaseIterable, Identifiable, Sendable {
    case english = "en"
    case hindi = "hi"
    case gujarati = "gu"

    var id: String { rawValue }

    /// BCP-47 locale identifier, India-region where available, used to pick a
    /// speech voice and to localize formatted values.
    var localeIdentifier: String {
        switch self {
        case .english: "en-IN"
        case .hindi: "hi-IN"
        case .gujarati: "gu-IN"
        }
    }

    var locale: Locale { Locale(identifier: localeIdentifier) }

    /// Endonym — shown in the picker so users recognise their own language.
    var nativeName: String {
        switch self {
        case .english: "English"
        case .hindi: "हिन्दी"
        case .gujarati: "ગુજરાતી"
        }
    }
}
