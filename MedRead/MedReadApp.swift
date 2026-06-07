//
//  MedReadApp.swift
//  MedRead
//
//  App entry point. Builds the local SwiftData container and injects the shared
//  services/managers into the environment.
//

import SwiftUI
import SwiftData

@main
struct MedReadApp: App {
    @State private var settings = AppSettings()
    @State private var appState = AppState()
    @State private var services = Services()
    @State private var speech = SpeechManager()
    @State private var notifications = NotificationManager()

    private let modelContainer = PersistenceController.makeContainer()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(settings)
                .environment(appState)
                .environment(services)
                .environment(speech)
                .environment(notifications)
                .task {
                    notifications.configure()
                }
        }
        .modelContainer(modelContainer)
    }
}
