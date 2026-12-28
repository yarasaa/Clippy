import AppKit
import CoreData
import XCTest
@testable import Clippy

final class HistoryRegression: XCTestCase {
    @MainActor
    private struct History {
        let persistence = PersistenceController(inMemory: true)
        let directory: URL
        let monitor: ClipboardMonitor
        var context: NSManagedObjectContext { persistence.container.viewContext }

        init(test: XCTestCase) throws {
            let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: false)
            test.addTeardownBlock { try FileManager.default.removeItem(at: url) }
            directory = url
            monitor = ClipboardMonitor(viewContext: persistence.container.viewContext, imageDirectory: url, changeCount: 0)
        }

        @discardableResult
        func insert(_ content: String, image: Bool = false, locked: Bool = false, code: Bool = false) -> ClipboardItemEntity {
            let item = ClipboardItemEntity(context: context)
            item.id = UUID()
            item.contentType = image ? "image" : "text"
            item.content = content
            item.isFavorite = false
            item.isPinned = false
            item.isCode = code
            item.isEncrypted = locked
            return item
        }

        func file(_ name: String, old: Bool = true) throws {
            let url = directory.appendingPathComponent(name)
            try Data([0x42]).write(to: url)
            if old {
                try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSinceNow: -600)],
                                                      ofItemAtPath: url.path)
            }
        }

        func files() throws -> Set<String> {
            Set(try FileManager.default.contentsOfDirectory(atPath: directory.path))
        }

        func savedContents() throws -> Set<String> {
            monitor.stopMonitoring()
            try context.save()
            context.reset()
            return Set(try context.fetch(ClipboardItemEntity.fetchRequest()).compactMap(\.content))
        }

        func pruner(enabled: Bool = true, delay: Duration = .seconds(10)) -> HistoryPruner {
            HistoryPruner(persistence: persistence, imageDirectory: directory, idleDelay: delay) {
                HistoryPruner.Limits(textLimit: 2, imageLimit: 1, isEnabled: enabled)
            }
        }
    }

    @MainActor
    func testPasteboardMarkersSkipAllRepresentations() {
        for type in ["org.nspasteboard.ConcealedType", "org.nspasteboard.TransientType", "com.yarasa.Clippy.paste"] {
            XCTAssertTrue(ClipboardMonitor.shouldIgnorePasteboard([.string, .png, .init(type)]))
        }
        XCTAssertFalse(ClipboardMonitor.shouldIgnorePasteboard([.string, .png]))
    }

    @MainActor
    func testHistoryPreservesLocksStarsPinsAndSnippets() throws {
        let history = try History(test: self)
        history.insert("normal")
        history.insert("locked", locked: true)
        history.insert("pinned").isPinned = true
        history.insert("favourite").isFavorite = true
        history.insert("snippet").keyword = ";demo"
        try history.context.save()
        history.monitor.clear(tab: .history)
        XCTAssertEqual(try history.savedContents(), ["locked", "pinned", "favourite", "snippet"])
    }

    @MainActor
    func testLaunchHonorsDisabledAutoPruneButManualCleanupStillWorks() async throws {
        let history = try History(test: self)
        let pruner = history.pruner(enabled: false)
        for index in 1...3 {
            history.insert("item \(index)").date = Date(timeIntervalSince1970: Double(index))
        }
        try history.context.save()
        XCTAssertNil(pruner.notifyInsert(count: 25))
        guard case .skippedDisabled = await pruner.pruneAutomatically() else {
            return XCTFail("Launch must respect the auto-prune toggle")
        }
        XCTAssertEqual(try history.savedContents(), ["item 1", "item 2", "item 3"])
        guard case .pruned(1, 0, 2) = await pruner.pruneNow() else {
            return XCTFail("Clean now should delete the oldest item")
        }
        XCTAssertEqual(try history.savedContents(), ["item 2", "item 3"])
    }

    @MainActor
    func testPruneCountsTextAndImagesSeparatelyAndKeepsProtectedFiles() async throws {
        let history = try History(test: self)
        let pruner = history.pruner()
        history.insert("pinned").isPinned = true
        history.insert("snippet").keyword = ";demo"
        history.insert("starred").isFavorite = true
        history.insert("locked", locked: true)
        for index in 1...4 {
            let date = Date(timeIntervalSince1970: Double(index))
            history.insert("text \(index)").date = date
            let name = "image\(index).jpg"
            try history.file(name)
            history.insert(name, image: true, locked: index == 1).date = date
        }
        try history.context.save()
        guard case .pruned(4, 2, 3) = await pruner.pruneAutomatically() else {
            return XCTFail("Expected two surplus text rows and two image rows")
        }
        XCTAssertEqual(try history.files(), ["image1.jpg", "image4.jpg"])
        XCTAssertEqual(try history.savedContents(), [
            "pinned", "snippet", "starred", "locked", "text 3", "text 4", "image1.jpg", "image4.jpg"
        ])
        guard case .noWorkNeeded(3) = await pruner.pruneAutomatically() else {
            return XCTFail("Protected items should not count against either limit")
        }
    }

    @MainActor
    func testPruneRespectsPendingLockBeforeDebouncedSave() async throws {
        let history = try History(test: self)
        let pruner = history.pruner()
        let oldest = history.insert("oldest")
        oldest.date = Date(timeIntervalSince1970: 0)
        for index in 1...3 {
            history.insert("item \(index)").date = Date(timeIntervalSince1970: Double(index))
        }
        try history.context.save()
        oldest.isEncrypted = true
        guard case .pruned(1, 0, 2) = await pruner.pruneAutomatically() else {
            return XCTFail("A pending lock must stay outside the cap")
        }
        XCTAssertEqual(try history.savedContents(), ["oldest", "item 2", "item 3"])
    }

    @MainActor
    func testProtectionsAddedDuringSweepKeepRowsAndFilesWithoutSavingOtherEdits() async throws {
        let history = try History(test: self)
        var rows: [ClipboardItemEntity] = []
        for index in 1...5 {
            let name = "image\(index).jpg"
            try history.file(name)
            let item = history.insert(name, image: true)
            item.date = Date(timeIntervalSince1970: Double(index))
            rows.append(item)
        }
        try history.context.save()
        var reads = 0
        let pruner = HistoryPruner(persistence: history.persistence, imageDirectory: history.directory) {
            reads += 1
            // Change the main context after the initial candidate fetch,
            // immediately before the background deletions would commit.
            if reads == 2 {
                rows[0].isEncrypted = true
                rows[1].isFavorite = true
                rows[2].isPinned = true
                rows[4].title = "Unsaved title"
            }
            return HistoryPruner.Limits(textLimit: 2, imageLimit: 1, isEnabled: true)
        }
        guard case .pruned(1, 1, 1) = await pruner.pruneAutomatically() else {
            return XCTFail("Only the oldest unprotected image may be removed")
        }
        XCTAssertEqual(rows[4].changedValues()["title"] as? String, "Unsaved title")
        let kept: Set<String> = ["image1.jpg", "image2.jpg", "image3.jpg", "image5.jpg"]
        XCTAssertEqual(try history.files(), kept)
        XCTAssertEqual(try history.savedContents(), kept)
    }

    @MainActor
    func testBatchedInsertsPruneImmediatelyAndIgnoreUpdates() async throws {
        let history = try History(test: self)
        let pruner = history.pruner(delay: .seconds(60))
        for index in 1...24 {
            history.insert("item \(index)").date = Date(timeIntervalSince1970: Double(index))
        }
        try history.context.save()
        let delayed = try XCTUnwrap(pruner.notifyInsert(count: 24))
        XCTAssertNil(pruner.notifyInsert(count: 0))
        XCTAssertFalse(delayed.isCancelled)
        history.insert("item 25").date = Date(timeIntervalSince1970: 25)
        try history.context.save()
        let immediate = try XCTUnwrap(pruner.notifyInsert(count: 1))
        XCTAssertTrue(delayed.isCancelled)
        await immediate.value
        XCTAssertEqual(try history.savedContents(), ["item 24", "item 25"])
    }

    @MainActor
    func testShortBurstSchedulesOneIdleCleanup() async throws {
        let history = try History(test: self)
        let pruner = history.pruner(delay: .milliseconds(10))
        for index in 1...3 {
            history.insert("item \(index)").date = Date(timeIntervalSince1970: Double(index))
        }
        try history.context.save()
        let first = try XCTUnwrap(pruner.notifyInsert(count: 2))
        let last = try XCTUnwrap(pruner.notifyInsert(count: 1))
        XCTAssertTrue(first.isCancelled)
        await last.value
        XCTAssertEqual(try history.savedContents(), ["item 2", "item 3"])
    }

    @MainActor
    func testImageAndCodeTabsKeepProtectedRowsAndFiles() throws {
        for tab in [ContentView.Tab.images, .code] {
            let history = try History(test: self)
            for name in ["protected.enc", "ordinary.png", "pinned.png"] {
                try history.file(name)
                let item = history.insert(name, image: true, locked: name == "protected.enc", code: tab == .code)
                item.isPinned = name == "pinned.png"
            }
            if tab == .code {
                history.insert("locked code", locked: true, code: true)
                history.insert("plain code", code: true)
            }
            try history.context.save()
            history.monitor.clear(tab: tab)
            var kept: Set<String> = ["protected.enc", "pinned.png"]
            XCTAssertEqual(try history.files(), kept)
            if tab == .code { kept.insert("locked code") }
            XCTAssertEqual(try history.savedContents(), kept)
        }
    }

    @MainActor
    func testTitleEditNeverRestoresStaleTextOrImagePath() throws {
        let history = try History(test: self)
        for image in [true, false] {
            let item = history.insert(image ? "original.jpg" : "original", image: image)
            let id = try XCTUnwrap(item.id)
            var draft = ClipboardDetailView.Draft()
            XCTAssertFalse(draft.hasChanges(for: item))
            draft.text = "earlier draft"
            let locked = image ? "original.jpg.enc" : "sealed value"
            item.isEncrypted = true
            item.content = locked
            draft.title = "Edited title"
            draft.apply(to: item)
            try history.context.save()
            history.context.reset()
            let saved = try XCTUnwrap(history.monitor.findEntity(for: id))
            XCTAssertEqual(saved.content, locked)
            XCTAssertEqual(saved.title, "Edited title")
            XCTAssertTrue(saved.isEncrypted)

            saved.isEncrypted = false
            saved.content = image ? "restored.jpg" : "restored"
            draft.text = nil
            draft.title = "New title"
            draft.apply(to: saved)
            XCTAssertEqual(saved.content, image ? "restored.jpg" : "restored")
            draft.text = "changed"
            draft.apply(to: saved)
            XCTAssertEqual(saved.content, image ? "restored.jpg" : "changed")
        }
    }

    @MainActor
    func testLateOCRChecksPendingLockPathAndDeletion() throws {
        let history = try History(test: self)
        defer { history.monitor.stopMonitoring() }
        let item = history.insert("photo.png", image: true)
        let id = try XCTUnwrap(item.id)
        try history.context.save()
        func deliver() {
            history.monitor.persistExtractedText("synthetic", promoteToCode: true, language: "tr",
                                                forItemID: id, imagePath: "photo.png")
        }
        item.isEncrypted = true
        deliver()
        XCTAssertNil(item.extractedText)
        XCTAssertNil(item.detectedLanguage)
        XCTAssertFalse(item.isCode)
        item.isEncrypted = false
        item.content = "replacement.png"
        deliver()
        XCTAssertNil(item.extractedText)
        item.content = "photo.png"
        deliver()
        XCTAssertEqual(item.extractedText, "synthetic")
        XCTAssertEqual(item.detectedLanguage, "tr")
        XCTAssertTrue(item.isCode)
        history.context.delete(item)
        deliver()
        XCTAssertNil(history.monitor.findEntity(for: id))
    }

    @MainActor
    func testLockedTextIsUnavailableToTemplateAndTitleGenerators() throws {
        let history = try History(test: self)
        let item = history.insert(String(repeating: "example ", count: 50))
        let id = try XCTUnwrap(item.id)
        XCTAssertNotNil(history.monitor.templateSample(for: id))
        XCTAssertNotNil(AutoTitleService.sourceText(for: item))
        item.isEncrypted = true
        XCTAssertNil(history.monitor.templateSample(for: id))
        XCTAssertNil(AutoTitleService.sourceText(for: item))
    }

    @MainActor
    func testOrphanCleanupSkipsPendingNewAndProtectedFiles() async throws {
        let history = try History(test: self)
        for name in ["referenced.enc", "pending.png", "orphan.png", "new.png"] {
            try history.file(name, old: name != "new.png")
        }
        history.insert("referenced.enc", image: true, locked: true)
        try history.context.save()
        history.insert("pending.png", image: true)
        let pruner = HistoryPruner(persistence: history.persistence, imageDirectory: history.directory)
        let result = try await pruner.reapOrphanedImages()
        XCTAssertEqual(result.count, 1)
        XCTAssertEqual(result.bytesFreed, 1)
        XCTAssertEqual(try history.files(), ["referenced.enc", "pending.png", "new.png"])
    }

    @MainActor
    func testFailedReferenceLookupStopsCleanup() async throws {
        enum LookupError: Error { case unavailable }
        let history = try History(test: self)
        try history.file("protected.enc")
        do {
            _ = try await HistoryPruner.orphanedImages(in: history.directory) { throw LookupError.unavailable }
            XCTFail("A failed fetch must not produce any deletion candidates")
        } catch LookupError.unavailable {}
        XCTAssertEqual(try history.files(), ["protected.enc"])
    }
}
