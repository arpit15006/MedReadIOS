//
//  AppColor.swift
//  MedRead
//
//  Semantic color tokens. Each maps to an asset-catalog color set that ships
//  light, dark, and high-contrast (Increase Contrast) variants. UI code must
//  use these tokens — never raw `Color(red:green:blue:)` — so that contrast,
//  dark mode, and accessibility variants are honored everywhere.
//
//  All text/background pairings are tuned to meet WCAG AA at minimum.
//

import SwiftUI

enum AppColor {
    /// Calm teal — brand identity, headers, primary surfaces.
    static let brand = Color("BrandPrimary")
    /// Warm human accent (amber/coral) — the primary call-to-action tint.
    static let accent = Color("ActionAccent")

    /// "Taken" / positive confirmation.
    static let success = Color("StatusSuccess")
    /// "Missed" / approaching expiry / low confidence.
    static let caution = Color("StatusCaution")
    /// Reserved strictly for genuine danger (e.g. expired medicine).
    static let danger = Color("StatusDanger")

    /// App-wide background — soft warm-neutral in light, true-dark in dark.
    static let background = Color("AppBackground")
    /// Raised card / grouped content surface.
    static let card = Color("CardBackground")

    /// Primary readable text.
    static let textPrimary = Color("TextPrimary")
    /// Secondary / supporting text (still AA against backgrounds).
    static let textSecondary = Color("TextSecondary")
}
