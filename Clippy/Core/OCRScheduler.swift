//
//  OCRScheduler.swift
//  Clippy
//
//  Serialises automatic (background) OCR.
//
//  Each image capture used to spawn its own detached task, so copying a
//  handful of screenshots in quick succession started that many Vision
//  recognitions at once — each holding its own full-resolution decode plus
//  Vision's internal IOSurface buffers. Measured on three 2400×1400
//  images: 158% CPU and a jump from 108 MB to 297 MB resident.
//
//  Running them one at a time caps peak memory at roughly one image's
//  worth. The only cost is that a burst finishes a little later, and
//  nothing is waiting on the result — the text lands in the item whenever
//  it's ready.
//
//  The interactive path (⇧⌘2 screen grab) deliberately does NOT go
//  through here: the user is waiting on that one, so it must never queue
//  behind background work.
//

import Foundation
import CoreGraphics
import ImageIO

actor OCRScheduler {
    static let shared = OCRScheduler()

    private init() {}

    /// Upper bound on the pixels handed to Vision.
    ///
    /// Text recognition doesn't get better once glyphs are comfortably
    /// resolved, but memory and time keep scaling with pixel count. A 6K
    /// screenshot decoded whole is ~80 MB; capped here it's ~36 MB. The
    /// bound is deliberately generous — at 4000px a 5120-wide screen is
    /// only scaled to 0.78x, so text that was 32px tall is still 25px,
    /// well inside what Vision reads reliably. Smaller images (the common
    /// case) are untouched.
    private static let maxPixelSize: CGFloat = 4000

    /// Decodes and recognises in one serialised step. Both halves are
    /// inside the actor on purpose: letting decodes run concurrently would
    /// reintroduce the memory spike this exists to prevent.
    func recognize(imageURL: URL, primaryHint: String) -> String {
        guard !Task.isCancelled else { return "" }
        return autoreleasepool {
            decodeAndRecognize(imageURL: imageURL, primaryHint: primaryHint)
        }
    }

    func classify(_ text: String) -> (code: Bool, language: String?) {
        let code = ClipboardMonitor.classifyCode(text)
        return (code, code ? nil : ClipboardMonitor.detectDominantLanguage(in: text))
    }

    private func decodeAndRecognize(imageURL: URL, primaryHint: String) -> String {
        guard let source = CGImageSourceCreateWithURL(imageURL as CFURL, nil) else {
            return ""
        }

        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: Self.maxPixelSize
        ]
        // CGImageSourceCreateThumbnailAtIndex only downsamples; for an
        // image already under the cap it returns full resolution, so this
        // is a ceiling rather than a forced resize.
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            return ""
        }

        guard !Task.isCancelled else { return "" }
        return VisionOCR.recognizeText(in: cgImage, primaryHint: primaryHint)
    }
}

/// One queue per clipboard monitor. Only the current job crosses to the
/// Vision actor. Pending jobs keep file URLs, never decoded screenshots.
@MainActor
final class AutoOCRQueue {
    private struct Key: Hashable {
        let itemID: UUID
        let imageURL: URL
    }

    private struct Job {
        let key: Key
        let primaryHint: String
        let isValid: @MainActor () -> Bool
        let onResult: @MainActor (String) async -> Void
    }

    private let recognize: @MainActor (URL, String) async -> String
    private var pending: [Job] = []
    private var scheduled: Set<Key> = []
    private var worker: Task<Void, Never>?

    convenience init() {
        self.init { url, hint in
            await OCRScheduler.shared.recognize(imageURL: url, primaryHint: hint)
        }
    }

    init(recognize: @escaping @MainActor (URL, String) async -> String) {
        self.recognize = recognize
    }

    func enqueue(itemID: UUID, imageURL: URL, primaryHint: String,
                 isValid: @escaping @MainActor () -> Bool,
                 onResult: @escaping @MainActor (String) async -> Void) {
        let key = Key(itemID: itemID, imageURL: imageURL)
        guard scheduled.insert(key).inserted else { return }
        pending.append(Job(key: key, primaryHint: primaryHint, isValid: isValid, onResult: onResult))
        startIfNeeded()
    }

    func cancelAll() {
        pending.removeAll()
        scheduled.removeAll()
        // A synchronous Vision call may already be running. Keep its worker
        // until it returns so newly queued jobs are validated only then.
        worker?.cancel()
    }

    private func startIfNeeded() {
        guard worker == nil, !pending.isEmpty else { return }
        worker = Task(priority: .utility) { [weak self] in
            guard let self else { return }
            defer {
                self.worker = nil
                self.startIfNeeded()
            }
            while !Task.isCancelled, !self.pending.isEmpty {
                let job = self.pending.removeFirst()
                guard job.isValid() else {
                    self.scheduled.remove(job.key)
                    continue
                }
                let text = await self.recognize(job.key.imageURL, job.primaryHint)
                // A restart may have queued this exact key again.
                guard !Task.isCancelled else { return }
                if !text.isEmpty, job.isValid() {
                    await job.onResult(text)
                }
                guard !Task.isCancelled else { return }
                self.scheduled.remove(job.key)
            }
        }
    }
}
