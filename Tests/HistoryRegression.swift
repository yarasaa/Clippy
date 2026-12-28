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
