//
//  AutoTitleService.swift
//  Clippy
//
//  Generates short, scannable titles for long clipboard items using
//  the configured AI provider — so a wall of 50 cards reads like a
//  list of subjects instead of a list of first-lines.
//
//  Cost-safety design: automatic generation runs ONLY when the
//  provider is local (Apple Intelligence / Ollama). With a cloud
//  provider every copy would be a billable API call the user never
//  explicitly asked for — that's a surprise invoice, so cloud users
//  simply don't get auto-titles (manual AI actions still work).
//
//  Titles land in the separate `autoTitle` field. The user's own
//  `title` (editable in the detail window) always wins and is never
//  overwritten.
//

import Foundation
import CoreData

@MainActor
final class AutoTitleService {
    static let shared = AutoTitleService()

    /// Minimum content length before a title adds value. Short items
    /// ARE their own title.
    static let minTextLength = 200
    static let minOCRLength = 100

    /// Serial FIFO — a burst of copies must not fire N parallel
    /// requests at a 3B on-device model.
    private var queue: [UUID] = []
    private var enqueued: Set<UUID> = []
    private var isProcessing = false

    private init() {}

    /// True when auto-titling is allowed to run right now.
    /// Local providers only — see cost-safety note in the header.
    static var isEligible: Bool {
        let s = SettingsManager.shared
        guard s.enableAI, s.enableAutoTitle else { return false }
        guard s.aiProvider == "apple" || s.aiProvider == "ollama" else { return false }
        return AIService.shared.isConfigured
    }

    func requestTitle(for itemID: UUID) {
        guard Self.isEligible else { return }
        guard enqueued.insert(itemID).inserted else { return }
        queue.append(itemID)
        processNextIfIdle()
    }

    private func processNextIfIdle() {
        guard !isProcessing, !queue.isEmpty else { return }
        isProcessing = true
        let itemID = queue.removeFirst()

        Task {
            await self.generateAndStoreTitle(for: itemID)
            self.enqueued.remove(itemID)
            self.isProcessing = false
            self.processNextIfIdle()
        }
    }

    private func generateAndStoreTitle(for itemID: UUID) async {
        // Use the same context as capture, OCR and locking. The source may
        // already be visible there while a debounced save is still pending.
        let context = PersistenceController.shared.container.viewContext
        let request = NSFetchRequest<ClipboardItemEntity>(entityName: "ClipboardItemEntity")
        request.predicate = NSPredicate(format: "id == %@", itemID as CVarArg)
        request.fetchLimit = 1
        guard let item = (try? context.fetch(request))?.first,
              let source = Self.sourceText(for: item) else { return }

        let capped = String(source.prefix(1_500))
        guard let raw = try? await AIService.shared.process(text: capped, action: .autoTitle) else {
            return
        }
        let title = Self.sanitize(raw)
        guard !title.isEmpty else { return }

        guard Self.sourceText(for: item) == source else { return }
        item.autoTitle = title
        do {
            try context.save()
        } catch {
            item.autoTitle = nil
            NSLog("[Clippy] Could not save auto-title: \(error.localizedDescription)")
        }
    }

    static func sourceText(for item: ClipboardItemEntity) -> String? {
        guard item.managedObjectContext != nil, !item.isDeleted, !item.isEncrypted,
              (item.title ?? "").isEmpty, (item.autoTitle ?? "").isEmpty,
              (item.keyword ?? "").isEmpty else { return nil }
        if item.contentType == "text", let text = item.content, text.count >= minTextLength {
            return text
        }
        if item.contentType == "image", let ocr = item.extractedText, ocr.count >= minOCRLength {
            return ocr
        }
        return nil
    }

    /// Model output → display-safe single-line title.
    static func sanitize(_ raw: String) -> String {
        var line = raw
            .components(separatedBy: .newlines)
            .first(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty }) ?? ""
        line = line.trimmingCharacters(in: .whitespacesAndNewlines)
        line = line.trimmingCharacters(in: CharacterSet(charactersIn: "\"'“”‘’«»"))
        while let last = line.last, ".!:;,".contains(last) {
            line.removeLast()
        }
        if line.count > 60 {
            line = String(line.prefix(60)).trimmingCharacters(in: .whitespaces)
        }
        return line
    }
}
