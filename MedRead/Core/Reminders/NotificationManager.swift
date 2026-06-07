//
//  NotificationManager.swift
//  MedRead
//
//  Schedules actionable local notifications for medicine reminders and handles
//  the user's response (Mark taken / Snooze / Skip). All local — no server.
//
//  NOTE: Adherence *history* (logging taken/missed over time) is a deferred
//  fast-follow feature (spec F-17). Here, "Mark taken" / "Skip" simply dismiss
//  the reminder, and "Snooze" reschedules it shortly after. The action wiring
//  is in place so history can be layered on later without changing the UX.
//

import Foundation
import UserNotifications
import Observation

@MainActor
@Observable
final class NotificationManager: NSObject {
    nonisolated static let categoryIdentifier = "MEDICINE_REMINDER"

    // Constants, accessed from the nonisolated notification delegate too.
    nonisolated private enum Action {
        static let taken = "ACTION_TAKEN"
        static let snooze = "ACTION_SNOOZE"
        static let skip = "ACTION_SKIP"
    }

    /// Minutes to push a dose back when the user snoozes.
    nonisolated private static let snoozeMinutes = 10

    private(set) var authorizationStatus: UNAuthorizationStatus = .notDetermined

    private let center = UNUserNotificationCenter.current()

    /// Registers the actionable category. Call once at launch.
    func configure() {
        let taken = UNNotificationAction(identifier: Action.taken, title: NSLocalizedString("notif_action_taken", comment: ""), options: [])
        let snooze = UNNotificationAction(identifier: Action.snooze, title: NSLocalizedString("notif_action_snooze", comment: ""), options: [])
        let skip = UNNotificationAction(identifier: Action.skip, title: NSLocalizedString("notif_action_skip", comment: ""), options: [.destructive])
        let category = UNNotificationCategory(
            identifier: Self.categoryIdentifier,
            actions: [taken, snooze, skip],
            intentIdentifiers: [],
            options: []
        )
        center.setNotificationCategories([category])
        center.delegate = self
        Task { await refreshAuthorizationStatus() }
    }

    @discardableResult
    func requestAuthorization() async -> Bool {
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        await refreshAuthorizationStatus()
        return granted
    }

    func refreshAuthorizationStatus() async {
        let settings = await center.notificationSettings()
        authorizationStatus = settings.authorizationStatus
    }

    // MARK: - Scheduling

    /// Schedules all notifications for a reminder, replacing any existing ones.
    func schedule(reminder: Reminder, medicineName: String, strength: String) async {
        await cancel(reminderID: reminder.id)
        guard reminder.isActive else { return }

        let content = makeContent(medicineName: medicineName, strength: strength)

        for (timeIndex, time) in reminder.times.enumerated() {
            switch reminder.frequency {
            case .daily:
                var comps = DateComponents()
                comps.hour = time.hour
                comps.minute = time.minute
                await add(content: content, dateComponents: comps,
                          identifier: identifier(reminder.id, timeIndex, weekday: nil))
            case .specificDays:
                for weekday in reminder.weekdays {
                    var comps = DateComponents()
                    comps.weekday = weekday
                    comps.hour = time.hour
                    comps.minute = time.minute
                    await add(content: content, dateComponents: comps,
                              identifier: identifier(reminder.id, timeIndex, weekday: weekday))
                }
            }
        }
    }

    /// Cancels every pending notification belonging to a reminder.
    func cancel(reminderID: UUID) async {
        let pending = await center.pendingNotificationRequests()
        let prefix = "reminder.\(reminderID.uuidString)"
        let ids = pending.map(\.identifier).filter { $0.hasPrefix(prefix) }
        center.removePendingNotificationRequests(withIdentifiers: ids)
    }

    private func makeContent(medicineName: String, strength: String) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = medicineName
        let bodyFormat = NSLocalizedString("notif_body", comment: "")
        content.body = strength.isEmpty ? NSLocalizedString("notif_body_plain", comment: "")
                                        : String(format: bodyFormat, strength)
        content.sound = .default
        content.categoryIdentifier = Self.categoryIdentifier
        content.userInfo = ["medicineName": medicineName, "strength": strength]
        return content
    }

    private func add(content: UNNotificationContent, dateComponents: DateComponents, identifier: String) async {
        let trigger = UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: true)
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
        try? await center.add(request)
    }

    private func identifier(_ id: UUID, _ timeIndex: Int, weekday: Int?) -> String {
        if let weekday {
            return "reminder.\(id.uuidString).\(timeIndex).\(weekday)"
        }
        return "reminder.\(id.uuidString).\(timeIndex)"
    }
}

extension NotificationManager: UNUserNotificationCenterDelegate {
    // Show banners even while the app is in the foreground.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound, .list]
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        guard response.actionIdentifier == Action.snooze else {
            // Taken / Skip / default: nothing persisted in the Launch Slice.
            return
        }
        // Reschedule a one-off reminder shortly after.
        let content = response.notification.request.content.mutableCopy() as? UNMutableNotificationContent
        guard let content else { return }
        let trigger = UNTimeIntervalNotificationTrigger(
            timeInterval: TimeInterval(Self.snoozeMinutes * 60),
            repeats: false
        )
        let request = UNNotificationRequest(
            identifier: "snooze.\(UUID().uuidString)",
            content: content,
            trigger: trigger
        )
        try? await center.add(request)
    }
}
