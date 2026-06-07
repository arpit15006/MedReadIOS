//
//  TextRecognizer.swift
//  MedRead
//
//  On-device text recognition (Vision). Runs entirely on the device — captured
//  frames and recognized text never leave the phone (Tier 1).
//
//  Returns the recognized lines unordered; the InterpretationEngine makes sense
//  of them. Recognition runs off the main actor.
//

import Foundation
import Vision
import CoreGraphics

nonisolated struct TextRecognizer: Sendable {
    enum RecognitionError: Error, Sendable {
        case noTextFound
        case failed(String)
    }

    /// Recognises text in an image. `preferredLanguages` are best-effort; Vision
    /// falls back to its defaults if a language isn't supported for OCR.
    ///
    /// Vision's request/handler types aren't Sendable, so they are created and
    /// used entirely inside the background closure (never captured across it).
    /// CGImage is Sendable, so it can be captured directly.
    func recognizeText(in cgImage: CGImage, preferredLanguages: [String] = ["en-US"]) async throws -> [String] {
        try await withCheckedThrowingContinuation { continuation in
            // Vision work is synchronous & CPU-heavy — keep it off the main actor.
            DispatchQueue.global(qos: .userInitiated).async {
                let request = VNRecognizeTextRequest()
                request.recognitionLevel = .accurate
                request.usesLanguageCorrection = true
                let supported = (try? request.supportedRecognitionLanguages()) ?? []
                let chosen = preferredLanguages.filter { supported.contains($0) }
                if !chosen.isEmpty {
                    request.recognitionLanguages = chosen
                }

                let handler = VNImageRequestHandler(cgImage: cgImage, orientation: .up, options: [:])
                do {
                    try handler.perform([request])
                    let observations = request.results ?? []
                    let lines = observations.compactMap { $0.topCandidates(1).first?.string }
                        .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                        .filter { !$0.isEmpty }
                    if lines.isEmpty {
                        continuation.resume(throwing: RecognitionError.noTextFound)
                    } else {
                        continuation.resume(returning: lines)
                    }
                } catch {
                    continuation.resume(throwing: RecognitionError.failed(error.localizedDescription))
                }
            }
        }
    }
}
