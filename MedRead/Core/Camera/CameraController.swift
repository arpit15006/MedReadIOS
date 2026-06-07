//
//  CameraController.swift
//  MedRead
//
//  Thin AVFoundation wrapper: live preview + single-frame capture. Frames are
//  processed on-device only and are never persisted or transmitted.
//
//  Graceful degradation: if the camera is unavailable (e.g. permission denied
//  or running on a device with no camera) the controller reports an accessible
//  status instead of crashing.
//

import Foundation
import AVFoundation
import CoreGraphics
import Observation

@MainActor
@Observable
final class CameraController: NSObject {
    enum Status: Equatable {
        case idle
        case unauthorized
        case unavailable
        case ready
    }

    let session = AVCaptureSession()
    private let photoOutput = AVCapturePhotoOutput()
    private let sessionQueue = DispatchQueue(label: "com.arpitpatel.MedRead.camera")
    private var isConfigured = false

    private(set) var status: Status = .idle

    /// Holds the in-flight capture continuation (one capture at a time).
    private var captureContinuation: CheckedContinuation<CGImage?, Never>?

    // MARK: - Permission + configuration

    /// Requests camera access (if needed) and configures the session.
    func prepare() async {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            break
        case .notDetermined:
            let granted = await AVCaptureDevice.requestAccess(for: .video)
            guard granted else { status = .unauthorized; return }
        default:
            status = .unauthorized
            return
        }
        configureIfNeeded()
    }

    private func configureIfNeeded() {
        guard !isConfigured else {
            status = .ready
            return
        }
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
              let input = try? AVCaptureDeviceInput(device: device) else {
            status = .unavailable
            return
        }

        session.beginConfiguration()
        session.sessionPreset = .photo
        if session.canAddInput(input) { session.addInput(input) }
        if session.canAddOutput(photoOutput) { session.addOutput(photoOutput) }
        session.commitConfiguration()
        isConfigured = true
        status = .ready
    }

    // MARK: - Run loop

    func start() {
        guard isConfigured else { return }
        // AVCaptureSession is thread-safe but not Sendable; run start/stop on the
        // session queue (off the main actor, as Apple requires).
        nonisolated(unsafe) let session = self.session
        sessionQueue.async {
            if !session.isRunning { session.startRunning() }
        }
    }

    func stop() {
        nonisolated(unsafe) let session = self.session
        sessionQueue.async {
            if session.isRunning { session.stopRunning() }
        }
    }

    // MARK: - Capture

    /// Captures a single frame and returns it as a CGImage (nil on failure).
    func capturePhoto() async -> CGImage? {
        guard isConfigured, status == .ready else { return nil }
        return await withCheckedContinuation { continuation in
            captureContinuation = continuation
            let settings = AVCapturePhotoSettings()
            photoOutput.capturePhoto(with: settings, delegate: self)
        }
    }

    private func finishCapture(with image: CGImage?) {
        captureContinuation?.resume(returning: image)
        captureContinuation = nil
    }
}

extension CameraController: AVCapturePhotoCaptureDelegate {
    nonisolated func photoOutput(
        _ output: AVCapturePhotoOutput,
        didFinishProcessingPhoto photo: AVCapturePhoto,
        error: Error?
    ) {
        let cgImage = photo.cgImageRepresentation()
        Task { @MainActor in
            self.finishCapture(with: cgImage)
        }
    }
}
