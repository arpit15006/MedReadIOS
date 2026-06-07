//
//  VoiceSearchController.swift
//  MedRead
//
//  On-device voice dictation for searching the cabinet. Uses Speech +
//  AVAudioEngine with `requiresOnDeviceRecognition` so audio stays on the phone
//  (Tier 1). Degrades gracefully when unavailable or unauthorized.
//

import Foundation
import Speech
import AVFoundation
import Observation

@MainActor
@Observable
final class VoiceSearchController {
    enum State: Equatable {
        case idle
        case listening
        case unavailable
    }

    private(set) var state: State = .idle
    /// Live transcript the search field binds to.
    var transcript: String = ""

    private let audioEngine = AVAudioEngine()
    private var recognizer: SFSpeechRecognizer?
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?

    /// Requests permission and begins listening. Returns false if unavailable.
    @discardableResult
    func start(language: AppLanguage) async -> Bool {
        stop()

        let speechOK = await Self.requestSpeechAuthorization()
        let micOK = await Self.requestMicAuthorization()
        guard speechOK, micOK else { state = .unavailable; return false }

        recognizer = SFSpeechRecognizer(locale: language.locale) ?? SFSpeechRecognizer()
        guard let recognizer, recognizer.isAvailable else { state = .unavailable; return false }

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        if recognizer.supportsOnDeviceRecognition {
            request.requiresOnDeviceRecognition = true
        }
        self.request = request

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .measurement, options: .duckOthers)
            try session.setActive(true, options: .notifyOthersOnDeactivation)

            let inputNode = audioEngine.inputNode
            let format = inputNode.outputFormat(forBus: 0)
            inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
                request.append(buffer)
            }
            audioEngine.prepare()
            try audioEngine.start()
        } catch {
            state = .unavailable
            return false
        }

        state = .listening
        task = recognizer.recognitionTask(with: request) { [weak self] result, error in
            Task { @MainActor in
                guard let self else { return }
                if let result {
                    self.transcript = result.bestTranscription.formattedString
                }
                if error != nil || (result?.isFinal ?? false) {
                    self.stop()
                }
            }
        }
        return true
    }

    func stop() {
        if audioEngine.isRunning {
            audioEngine.stop()
            audioEngine.inputNode.removeTap(onBus: 0)
        }
        request?.endAudio()
        task?.cancel()
        request = nil
        task = nil
        if state == .listening { state = .idle }
    }

    private static func requestSpeechAuthorization() async -> Bool {
        await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status == .authorized)
            }
        }
    }

    private static func requestMicAuthorization() async -> Bool {
        await withCheckedContinuation { continuation in
            AVAudioApplication.requestRecordPermission { granted in
                continuation.resume(returning: granted)
            }
        }
    }
}
