//
//  Spacing.swift
//  MedRead
//
//  Spacing and sizing tokens. Tap targets are deliberately generous — the
//  primary users are elderly / low-vision, so the minimum interactive size is
//  well above Apple's 44pt floor.
//

import CoreGraphics

enum Spacing {
    static let xs: CGFloat = 4
    static let sm: CGFloat = 8
    static let md: CGFloat = 16
    static let lg: CGFloat = 24
    static let xl: CGFloat = 32
    static let xxl: CGFloat = 48

    /// Standard screen edge padding.
    static let screen: CGFloat = 20
    /// Corner radius for cards and large buttons.
    static let cardRadius: CGFloat = 20
    /// Minimum height for primary interactive controls (≫ 44pt HIG floor).
    static let minTapTarget: CGFloat = 60
}
