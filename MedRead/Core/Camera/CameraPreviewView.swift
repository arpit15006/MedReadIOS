//
//  CameraPreviewView.swift
//  MedRead
//
//  SwiftUI wrapper around AVCaptureVideoPreviewLayer for the live preview.
//  The whole preview is a capture target; tapping anywhere triggers capture
//  (handled by the parent view), so this view itself stays accessibility-quiet.
//

import SwiftUI
import AVFoundation

struct CameraPreviewView: UIViewRepresentable {
    let session: AVCaptureSession

    func makeUIView(context: Context) -> PreviewUIView {
        let view = PreviewUIView()
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ uiView: PreviewUIView, context: Context) {
        uiView.previewLayer.session = session
    }

    /// A UIView whose backing layer is an AVCaptureVideoPreviewLayer.
    final class PreviewUIView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var previewLayer: AVCaptureVideoPreviewLayer {
            // Safe: layerClass guarantees the backing layer type.
            layer as! AVCaptureVideoPreviewLayer
        }
    }
}
