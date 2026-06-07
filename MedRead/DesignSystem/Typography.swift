//
//  Typography.swift
//  MedRead
//
//  Type tokens built on the system font with Dynamic Type text styles so they
//  scale all the way to the largest accessibility sizes automatically. We never
//  hardcode point sizes for body content; we lean on `.font(.title)` etc. and
//  expose a few rounded, weight-tuned helpers for emphasis.
//

import SwiftUI

extension Font {
    /// Large, friendly screen titles.
    static var appLargeTitle: Font { .system(.largeTitle, design: .rounded, weight: .bold) }
    /// Section / card titles.
    static var appTitle: Font { .system(.title2, design: .rounded, weight: .semibold) }
    /// Emphasised reading output (e.g. the medicine name on the result screen).
    static var appReading: Font { .system(.title, design: .rounded, weight: .bold) }
    /// Standard readable body.
    static var appBody: Font { .system(.body, design: .rounded) }
    /// Supporting / caption text — still respects Dynamic Type.
    static var appCaption: Font { .system(.subheadline, design: .rounded) }
    /// Prominent button label.
    static var appButton: Font { .system(.title3, design: .rounded, weight: .semibold) }
}
