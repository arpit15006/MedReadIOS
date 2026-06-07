//
//  AppState.swift
//  MedRead
//
//  Lightweight app-wide navigation state shared across the tab UI and App
//  Intents (so Siri/Shortcuts can route the user to the right screen).
//

import SwiftUI
import Observation

@MainActor
@Observable
final class AppState {
    enum Tab: Hashable {
        case read, cabinet, reminders, settings
    }

    var selectedTab: Tab = .read

    /// Posted by ScanMedicineIntent when Siri/Shortcuts asks to start a scan.
    static let startScanNotification = Notification.Name("MedRead.startScan")

    func routeToScan() {
        selectedTab = .read
    }
}
