import Foundation
import ImageIO
import Vision

@objc nonisolated enum VisionMode: Int { case history, screenshot, manual }

/// Only pixels and results cross the app-scoped XPC connection.
/// The service never receives a filename, the clipboard or a database handle.
@objc(ClippyVisionService)
nonisolated protocol VisionService {
    func scan(_ image: Data, width: Double, height: Double, hint: String,
              reply: @escaping (Data?) -> Void)
    func recognize(_ image: Data, mode: VisionMode, hint: String,
                   reply: @escaping (String?) -> Void)
    /// JSON-encoded `[CGRect]`: text boxes in pixel coordinates, origin top-left.
    func textBoxes(_ image: Data, reply: @escaping (Data?) -> Void)
}

nonisolated enum VisionInput {
    static func text(_ data: Data, mode: VisionMode, hint: String) -> String? {
        guard let image = decode(data, history: mode == .history) else { return nil }
        if mode == .manual { return VisionOCR.manualText(in: image, primaryHint: hint) }
        return VisionOCR.recognizeText(in: image, primaryHint: hint)
    }

    static func textBoxes(_ data: Data) -> [CGRect]? {
        guard let image = decode(data, history: false) else { return nil }
        return textBoxes(in: image)
    }

    /// Every text box in the image, in pixel coordinates with the origin at
    /// the top-left — the same space the editor's annotation rects use.
    /// Fast recognition is enough: only the boxes are used, not the text.
    static func textBoxes(in image: CGImage) -> [CGRect] {
        let width = CGFloat(image.width)
        let height = CGFloat(image.height)
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .fast
        request.usesLanguageCorrection = false
        let handler = VNImageRequestHandler(cgImage: image, options: [:])
        guard (try? handler.perform([request])) != nil else { return [] }
        return (request.results ?? []).map { observation in
            let box = observation.boundingBox   // normalized, origin bottom-left
            return CGRect(x: box.minX * width,
                          y: (1 - box.minY - box.height) * height,
                          width: box.width * width,
                          height: box.height * height)
        }
    }

    static func decode(_ data: Data, history: Bool) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        guard history else { return CGImageSourceCreateImageAtIndex(source, 0, nil) }
        // Preserve the existing 4000-pixel cap for automatic history OCR.
        // Editor redaction always runs at the original resolution.
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: 4000
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}
