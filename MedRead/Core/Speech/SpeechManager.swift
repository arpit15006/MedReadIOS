//
//  SpeechManager.swift
//  MedRead
//
//  Multilingual text-to-speech over AVSpeechSynthesizer. Audio-first output is
//  the heart of the app for blind / low-vision / low-literacy users.
//
//  Design notes:
//   • Speaks an ordered list of phrases as one queued sequence.
//   • Picks the best available voice for the chosen language; if none is
//     installed it still speaks using the default voice (graceful degradation).
//   • Remembers the last spoken phrases so "repeat last reading" works.
//

import Foundation
import AVFoundation
import Observation

@MainActor
@Observable
final class SpeechManager: NSObject, AVSpeechSynthesizerDelegate {
    private let synthesizer = AVSpeechSynthesizer()

    /// Whether speech is currently being produced (drives UI + accessibility).
    private(set) var isSpeaking = false

    /// The phrases from the most recent `speak` call, for "repeat".
    private(set) var lastPhrases: [String] = []
    private var lastLanguage: AppLanguage = .english
    private var lastRate: Double = 0.45

    override init() {
        super.init()
        synthesizer.delegate = self
        configureAudioSession()
    }

    private func configureAudioSession() {
        // Play speech even if the silent switch is on — users rely on hearing it.
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
        try? session.setActive(true, options: [])
    }

    /// Speak an ordered set of phrases in the given language and rate (0...1).
    func speak(_ phrases: [String], language: AppLanguage, rate: Double) {
        let clean = phrases.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        guard !clean.isEmpty else { return }

        lastPhrases = clean
        lastLanguage = language
        lastRate = rate

        stop()
        // Voice search may have left the session in record mode — restore playback.
        configureAudioSession()
        let voice = bestVoice(for: language)
        for phrase in clean {
            let utterance = AVSpeechUtterance(string: phrase)
            utterance.voice = voice
            utterance.rate = Self.mappedRate(rate)
            utterance.postUtteranceDelay = 0.25
            synthesizer.speak(utterance)
        }
        isSpeaking = true
    }

    /// Convenience for a single phrase.
    func speak(_ text: String, language: AppLanguage, rate: Double) {
        speak([text], language: language, rate: rate)
    }

    /// Re-speak the most recent phrases.
    func repeatLast() {
        guard !lastPhrases.isEmpty else { return }
        speak(lastPhrases, language: lastLanguage, rate: lastRate)
    }

    func stop() {
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        isSpeaking = false
    }

    // MARK: - Voice selection

    private func bestVoice(for language: AppLanguage) -> AVSpeechSynthesisVoice? {
        let target = language.localeIdentifier
        let voices = AVSpeechSynthesisVoice.speechVoices()
        // Exact locale match (e.g. hi-IN) first, then language-prefix match.
        if let exact = voices.first(where: { $0.language.caseInsensitiveCompare(target) == .orderedSame }) {
            return exact
        }
        let prefix = String(target.prefix(2))
        if let byLanguage = voices.first(where: { $0.language.lowercased().hasPrefix(prefix) }) {
            return byLanguage
        }
        // Fall back to a constructed voice or the system default (nil).
        return AVSpeechSynthesisVoice(language: target)
    }

    /// Maps our normalized 0...1 rate onto AVSpeechUtterance's min...max range,
    /// keeping a calm default that suits elderly listeners.
    private static func mappedRate(_ rate: Double) -> Float {
        let minRate = AVSpeechUtteranceMinimumSpeechRate
        let maxRate = AVSpeechUtteranceDefaultSpeechRate // cap at default; faster is hard to follow
        let clamped = Float(min(max(rate, 0), 1))
        return minRate + (maxRate - minRate) * clamped
    }

    // MARK: - AVSpeechSynthesizerDelegate

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in
            // Only the last utterance in the queue clears the speaking state.
            // Read the main-actor-isolated stored synthesizer (not the param) to
            // avoid sending a non-Sendable value across the actor boundary.
            if !self.synthesizer.isSpeaking { self.isSpeaking = false }
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in self.isSpeaking = false }
    }
}
