//
//  RootView.swift
//  MedRead
//
//  Top-level navigation: onboarding gate, then the main tab bar. Applies the
//  user's language (locale), text-size floor, and routes Siri/Shortcuts intents.
//

import SwiftUI

struct RootView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(AppState.self) private var appState

    var body: some View {
        @Bindable var appState = appState
        Group {
            if settings.hasOnboarded {
                TabView(selection: $appState.selectedTab) {
                    ReadingView()
                        .tabItem { Label(settings.t("tab_read"), systemImage: "text.viewfinder") }
                        .tag(AppState.Tab.read)

                    CabinetView()
                        .tabItem { Label(settings.t("tab_cabinet"), systemImage: "tray.full.fill") }
                        .tag(AppState.Tab.cabinet)

                    RemindersOverviewView()
                        .tabItem { Label(settings.t("tab_reminders"), systemImage: "bell.fill") }
                        .tag(AppState.Tab.reminders)

                    SettingsView()
                        .tabItem { Label(settings.t("tab_settings"), systemImage: "gearshape.fill") }
                        .tag(AppState.Tab.settings)
                }
            } else {
                OnboardingView()
            }
        }
        // Localized formatting (dates/numbers) follows the chosen language.
        .environment(\.locale, settings.language.locale)
        // Never let text get smaller than the user's chosen floor.
        .dynamicTypeSize(settings.textSize.minimumDynamicType...DynamicTypeSize.accessibility5)
        .onReceive(NotificationCenter.default.publisher(for: AppState.startScanNotification)) { _ in
            appState.routeToScan()
        }
    }
}
