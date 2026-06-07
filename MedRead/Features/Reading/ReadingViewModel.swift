//
//  ReadingViewModel.swift
//  MedRead
//
//  Drives the core read-aloud flow: capture → recognize → interpret → speak →
//  look up uses. Pure orchestration; all heavy work lives in the core layers.
//

import SwiftUI
import Observation

@MainActor
@Observable
final class ReadingViewModel {
    enum Phase: Equatable {
        case scanning          // live camera, waiting for a tap
        case processing        // recognizing + interpreting
        case result            // a reading is shown
        case error(String)     // accessible, actionable message
    }

    private(set) var phase: Phase = .scanning
    private(set) var interpreted: InterpretedMedicine?
    private(set) var knowledge: MedicineKnowledge?
    private(set) var isLoadingKnowledge = false

    private let services: Services
    private let speech: SpeechManager
    private let settings: AppSettings

    init(services: Services, speech: SpeechManager, settings: AppSettings) {
        self.services = services
        self.speech = speech
        self.settings = settings
    }

    // MARK: - Flow

    /// Captures a frame, recognizes text, interprets it, then speaks the result.
    func capture(using camera: CameraController) async {
        phase = .processing
        Haptics.capture()

        guard let image = await camera.capturePhoto() else {
            await fail(settings.t("error_capture"))
            return
        }

        do {
            let lines = try await services.recognizer.recognizeText(
                in: image,
                preferredLanguages: ["en-US"]
            )
            // Interpretation (incl. the one-time ~200k-entry index build) runs off
            // the main actor so the UI never stalls.
            let engine = services.engine
            let result = await Task.detached(priority: .userInitiated) {
                engine.interpret(lines: lines)
            }.value
            guard result.hasName || result.strength != nil else {
                await fail(settings.t("error_no_text"))
                return
            }
            interpreted = result
            phase = .result
            Haptics.success()
            speakReading()
            await loadKnowledge(for: result)
        } catch {
            await fail(settings.t("error_no_text"))
        }
    }

    private func fail(_ message: String) async {
        Haptics.error()
        phase = .error(message)
    }

    /// Returns to the live camera for another reading.
    func reset() {
        speech.stop()
        interpreted = nil
        knowledge = nil
        phase = .scanning
    }

    // MARK: - Speech

    /// Speaks the reading in a fixed, sensible order: name → strength → expiry.
    func speakReading() {
        guard let interpreted else { return }
        speech.speak(spokenPhrases(for: interpreted), language: settings.language, rate: settings.speechRate)
    }

    func repeatReading() {
        speech.repeatLast()
    }

    func spokenPhrases(for medicine: InterpretedMedicine) -> [String] {
        var phrases: [String] = []

        if let name = medicine.name {
            if name.isReliable {
                phrases.append(settings.t("speak_name", name.value))
            } else {
                phrases.append(settings.t("speak_name_uncertain", name.value))
            }
        } else {
            phrases.append(settings.t("speak_name_unknown"))
        }

        if let strength = medicine.strength {
            phrases.append(strength.isReliable
                ? settings.t("speak_strength", strength.value)
                : settings.t("speak_strength_uncertain", strength.value))
        }

        if let expiry = medicine.expiry {
            let dateStr = expiry.value.formatted(.dateTime.month(.wide).year().locale(settings.language.locale))
            if expiry.value < Calendar.current.startOfDay(for: .now) {
                phrases.append(settings.t("speak_expired", dateStr))
            } else if expiry.isReliable {
                phrases.append(settings.t("speak_expiry", dateStr))
            } else {
                phrases.append(settings.t("speak_expiry_uncertain", dateStr))
            }
        }

        return phrases
    }

    // MARK: - Knowledge

    private func loadKnowledge(for medicine: InterpretedMedicine) async {
        guard let salt = medicine.matchedSalt, !salt.isEmpty else {
            knowledge = nil
            return
        }
        isLoadingKnowledge = true
        knowledge = await services.knowledge.uses(forSalt: salt)
        isLoadingKnowledge = false
    }

    // MARK: - Saving

    /// Builds a Medicine model from the current reading for saving to the cabinet.
    func makeMedicineForSaving() -> Medicine? {
        guard let interpreted, let name = interpreted.name else { return nil }
        return Medicine(
            brandName: name.value,
            salt: interpreted.matchedSalt ?? "",
            strength: interpreted.strength?.value ?? "",
            expiry: interpreted.expiry?.value,
            manufacturer: interpreted.manufacturer?.value,
            batch: interpreted.batch?.value
        )
    }
}
