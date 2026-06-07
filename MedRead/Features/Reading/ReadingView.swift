//
//  ReadingView.swift
//  MedRead
//
//  The home of the core flow. Shows a live camera preview where tapping
//  anywhere captures a frame to read aloud. Fully VoiceOver-operable.
//

import SwiftUI

struct ReadingView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(Services.self) private var services
    @Environment(SpeechManager.self) private var speech
    @Environment(AppState.self) private var appState

    @State private var camera = CameraController()
    @State private var vm: ReadingViewModel?

    var body: some View {
        Group {
            if let vm {
                content(vm: vm)
            } else {
                ProgressView()
            }
        }
        .task {
            if vm == nil {
                vm = ReadingViewModel(services: services, speech: speech, settings: settings)
            }
            await camera.prepare()
            camera.start()
        }
        .onDisappear { camera.stop() }
        .onReceive(NotificationCenter.default.publisher(for: AppState.startScanNotification)) { _ in
            vm?.reset()
        }
    }

    @ViewBuilder
    private func content(vm: ReadingViewModel) -> some View {
        switch vm.phase {
        case .scanning, .processing:
            scanScreen(vm: vm)
        case .result:
            ResultView(vm: vm)
        case .error(let message):
            errorScreen(message: message, vm: vm)
        }
    }

    // MARK: - Scan screen

    @ViewBuilder
    private func scanScreen(vm: ReadingViewModel) -> some View {
        ZStack {
            switch camera.status {
            case .ready:
                cameraScanner(vm: vm)
            case .unauthorized:
                permissionMessage()
            case .unavailable:
                infoMessage(icon: "camera.fill", text: settings.t("camera_unavailable"))
            case .idle:
                Color.black.ignoresSafeArea()
                ProgressView().tint(.white)
            }
        }
    }

    @ViewBuilder
    private func cameraScanner(vm: ReadingViewModel) -> some View {
        ZStack {
            CameraPreviewView(session: camera.session)
                .ignoresSafeArea()
                .accessibilityHidden(true)

            // Guidance + whole-screen capture button.
            VStack {
                Text(settings.t("scan_instruction"))
                    .font(.appTitle)
                    .foregroundStyle(.white)
                    .padding(Spacing.md)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: Spacing.cardRadius))
                    .padding(.top, Spacing.lg)
                    .accessibilityHidden(true)
                Spacer()
            }

            Button {
                Task { await vm.capture(using: camera) }
            } label: {
                Color.clear.contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(settings.t("a11y_capture"))
            .accessibilityHint(settings.t("a11y_capture_hint"))

            if vm.phase == .processing {
                ZStack {
                    Color.black.opacity(0.55).ignoresSafeArea()
                    VStack(spacing: Spacing.md) {
                        ProgressView().controlSize(.large).tint(.white)
                        Text(settings.t("reading_label"))
                            .font(.appTitle)
                            .foregroundStyle(.white)
                    }
                }
                .accessibilityElement()
                .accessibilityLabel(settings.t("reading_label"))
                .accessibilityAddTraits(.updatesFrequently)
            }
        }
    }

    // MARK: - Messages

    @ViewBuilder
    private func permissionMessage() -> some View {
        VStack(spacing: Spacing.lg) {
            Image(systemName: "camera.metering.none")
                .font(.system(size: 64))
                .foregroundStyle(AppColor.caution)
                .accessibilityHidden(true)
            Text(settings.t("camera_denied"))
                .font(.appTitle)
                .multilineTextAlignment(.center)
            Button {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            } label: {
                Text(settings.t("open_settings"))
            }
            .buttonStyle(PrimaryButtonStyle(tint: AppColor.brand))
        }
        .padding(Spacing.screen)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AppColor.background.ignoresSafeArea())
    }

    @ViewBuilder
    private func infoMessage(icon: String, text: String) -> some View {
        VStack(spacing: Spacing.lg) {
            Image(systemName: icon)
                .font(.system(size: 64))
                .foregroundStyle(AppColor.textSecondary)
                .accessibilityHidden(true)
            Text(text)
                .font(.appTitle)
                .multilineTextAlignment(.center)
        }
        .padding(Spacing.screen)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AppColor.background.ignoresSafeArea())
    }

    @ViewBuilder
    private func errorScreen(message: String, vm: ReadingViewModel) -> some View {
        VStack(spacing: Spacing.lg) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 64))
                .foregroundStyle(AppColor.caution)
                .accessibilityHidden(true)
            Text(message)
                .font(.appTitle)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
            Button {
                vm.reset()
            } label: {
                Text(settings.t("try_again"))
            }
            .buttonStyle(PrimaryButtonStyle())
        }
        .padding(Spacing.screen)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AppColor.background.ignoresSafeArea())
    }
}
