//
//  Haptics.swift
//  MedRead
//
//  Thin wrapper over UINotificationFeedbackGenerator / UIImpactFeedbackGenerator.
//  Haptics back up audio and visual feedback for capture / success / error —
//  important for blind and low-vision users who can't rely on the screen.
//

import UIKit

@MainActor
enum Haptics {
    static func capture() {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    static func success() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    static func warning() {
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
    }

    static func error() {
        UINotificationFeedbackGenerator().notificationOccurred(.error)
    }

    static func selection() {
        UISelectionFeedbackGenerator().selectionChanged()
    }
}
