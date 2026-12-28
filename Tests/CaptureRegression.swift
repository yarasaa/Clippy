import CoreData
import XCTest
@testable import Clippy

final class CaptureRegression: XCTestCase {
    @MainActor
    func testFastPollingIsLimitedToRecentActivity() {
        XCTAssertLessThan(ClipboardMonitor.pollingInterval(idle: .zero), .milliseconds(100))
        XCTAssertEqual(ClipboardMonitor.pollingInterval(idle: .seconds(1)), .milliseconds(500))
        XCTAssertEqual(ClipboardMonitor.pollingInterval(idle: .seconds(22)), .milliseconds(500))
        XCTAssertEqual(ClipboardMonitor.pollingInterval(idle: .seconds(30)), .seconds(1))
        XCTAssertEqual(ClipboardMonitor.pollingInterval(idle: .seconds(45)), .seconds(2))
    }

    @MainActor
    func testStoredPrefixPreservesGraphemesAndDuplicateComparison() throws {
        let store = PersistenceController(inMemory: true)
        let context = store.container.viewContext
        let monitor = ClipboardMonitor(viewContext: context, changeCount: 0)
        let prefix = "İş👩🏽‍💻"
        XCTAssertEqual(ClipboardMonitor.storableText(prefix + " longer", limit: 3), prefix)
        XCTAssertEqual(ClipboardMonitor.storableText(prefix, limit: .max), prefix)
        let half = String(repeating: "x", count: 100_000)
        let row = ClipboardItemEntity(context: context)
        row.id = UUID()
        row.contentType = "text"
        row.isFavorite = false
        row.date = Date()
        row.content = half + "a" + half
        try context.save()
        XCTAssertTrue(monitor.isDuplicateText(ClipboardMonitor.storableText(half + "a" + half + "!", limit: 200_001)))
        XCTAssertFalse(monitor.isDuplicateText(half + "b" + half))
    }

    @MainActor
    func testOnlyRelevantSnippetEditsInvalidateKeywordCache() throws {
        let store = PersistenceController(inMemory: true)
        let context = store.container.viewContext
        let row = ClipboardItemEntity(context: context)
        row.contentType = "text"
        row.content = "plain"
        row.id = UUID()
        XCTAssertFalse(ClipboardMonitor.needsKeywordRefresh(context))
        row.keyword = ";note"
        XCTAssertTrue(ClipboardMonitor.needsKeywordRefresh(context))
        try context.save()
        row.usageCount += 1
        XCTAssertFalse(ClipboardMonitor.needsKeywordRefresh(context))
        row.content = "changed"
        XCTAssertTrue(ClipboardMonitor.needsKeywordRefresh(context))
        try context.save()
        row.isEncrypted = true
        XCTAssertTrue(ClipboardMonitor.needsKeywordRefresh(context))
        try context.save()
        row.keyword = nil
        XCTAssertTrue(ClipboardMonitor.needsKeywordRefresh(context))
        context.rollback()
        context.delete(row)
        XCTAssertTrue(ClipboardMonitor.needsKeywordRefresh(context))
    }

    @MainActor
    func testStopCommitsPendingChanges() throws {
        let store = PersistenceController(inMemory: true)
        let context = store.container.viewContext
        let monitor = ClipboardMonitor(viewContext: context, changeCount: 0)
        monitor.addNewItem(ClipboardItem(content: "pending", date: Date()))
        monitor.stopMonitoring()
        XCTAssertFalse(context.hasChanges)
        context.reset()
        XCTAssertEqual(try context.count(for: ClipboardItemEntity.fetchRequest()), 1)
    }
}
