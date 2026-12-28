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

actor OCRScheduler {
    static let shared = OCRScheduler()

    private init() {}

    func classify(_ text: String) -> (code: Bool, language: String?) {
        let code = ClipboardMonitor.classifyCode(text)
        return (code, code ? nil : ClipboardMonitor.detectDominantLanguage(in: text))
    }
}

/// Only the current job is sent to the Vision service. Pending jobs
/// keep file URLs, never decoded screenshots.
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
            await VisionClient.fileText(url, mode: .history, hint: hint)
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
