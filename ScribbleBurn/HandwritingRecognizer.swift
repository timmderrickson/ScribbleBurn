//
//  HandwritingRecognizer.swift
//  ScribbleBurn
//
//  Converts handwritten PencilKit strokes into typed text using the on-device
//  Vision framework. Everything runs locally — nothing leaves the device, in
//  keeping with the app's privacy promise. Recognition is best-effort: messy
//  handwriting may come back empty or imperfect, which the caller handles
//  gracefully.
//

import PencilKit
import Vision
import UIKit

enum HandwritingRecognizer {
    /// Renders the drawing and asks Vision to read it back as text.
    /// Calls `completion` on the main queue with the recognized text
    /// (empty string when there is nothing legible).
    static func recognize(_ drawing: PKDrawing,
                          completion: @escaping (String) -> Void) {
        let bounds = drawing.bounds

        // Nothing meaningful drawn yet.
        guard bounds.width > 2, bounds.height > 2 else {
            DispatchQueue.main.async { completion("") }
            return
        }

        // Render the strokes at a generous scale, then composite onto an opaque
        // white background — Vision reads dark-on-light far more reliably than
        // ink floating on transparency.
        let scale: CGFloat = 3
        let strokeImage = drawing.image(from: bounds, scale: scale)

        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1   // strokeImage is already pre-scaled
        let renderer = UIGraphicsImageRenderer(size: strokeImage.size, format: format)
        let composited = renderer.image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(origin: .zero, size: strokeImage.size))
            strokeImage.draw(at: .zero)
        }

        guard let cgImage = composited.cgImage else {
            DispatchQueue.main.async { completion("") }
            return
        }

        let request = VNRecognizeTextRequest { request, _ in
            let text = (request.results as? [VNRecognizedTextObservation])?
                .compactMap { $0.topCandidates(1).first?.string }
                .joined(separator: "\n") ?? ""
            DispatchQueue.main.async { completion(text) }
        }
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true

        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                try handler.perform([request])
            } catch {
                DispatchQueue.main.async { completion("") }
            }
        }
    }
}
