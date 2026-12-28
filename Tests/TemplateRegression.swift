import XCTest
@testable import Clippy

final class TemplateRegression: XCTestCase {
    @MainActor
    private final class History {
        let defaults: UserDefaults
        var detector: TemplateDetector
        var items: [UUID: String] = [:]
        var now = Date(timeIntervalSince1970: 1_800_000_000)

        init(defaults: UserDefaults) {
            self.defaults = defaults
            detector = TemplateDetector(defaults: defaults)
        }

        func restart() {
            detector = TemplateDetector(defaults: defaults)
        }

        @discardableResult
        func copy(_ text: String) -> UUID {
            let id = UUID()
            items[id] = text
            detector.observe(text, id: id, now: now)
            return id
        }

        @discardableResult
        func copySeries(_ subject: String) -> [UUID] {
            (101...103).map { copy("Your \(subject) reference is #\($0)") }
        }

        func openMenu() -> [UUID]? {
            detector.takeSuggestion(now: now) { items[$0] }
        }
    }

    @MainActor
    private func makeHistory() throws -> History {
        let suite = "Clippy.TemplateRegression.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        addTeardownBlock {
            UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite)
        }
        return History(defaults: defaults)
    }

    @MainActor
    func testThreeDifferentExamplesAreRequiredAcrossRestarts() throws {
        let history = try makeHistory()
        history.copy("Your order reference is #101")
        history.copy("Your order reference is #101")
        let newest = history.copy("  YOUR ORDER  REFERENCE IS #101 ")
        let second = history.copy("Your order reference is #102")
        XCTAssertNil(history.openMenu())
        history.restart()
        let third = history.copy("Your order reference is #103")
        XCTAssertEqual(history.openMenu(), [third, second, newest])
        XCTAssertNil(history.openMenu())
    }

    @MainActor
    func testOnlyLatestPatternAppearsAndNothingQueuesForTomorrow() throws {
        let history = try makeHistory()
        history.copySeries("order")
        history.now.addTimeInterval(5)
        let latest = history.copySeries("invoice")
        XCTAssertEqual(history.openMenu(), Array(latest.reversed()))
        history.restart()
        history.now.addTimeInterval(86_399)
        history.copySeries("shipment")
        XCTAssertNil(history.openMenu())
        history.now.addTimeInterval(1)
        XCTAssertNil(history.openMenu())
        history.copySeries("invoice")
        XCTAssertNil(history.openMenu(), "A shown pattern stays quiet beyond the daily limit")
        history.copySeries("delivery")
        XCTAssertEqual(history.openMenu()?.count, 3)
    }

    @MainActor
    func testDismissalPausesEveryPatternForSevenDays() throws {
        let history = try makeHistory()
        history.copySeries("order")
        XCTAssertNotNil(history.openMenu())
        history.detector.snooze(now: history.now)
        history.restart()
        history.now.addTimeInterval(7 * 86_400 - 1)
        history.copySeries("invoice")
        XCTAssertNil(history.openMenu())
        history.now.addTimeInterval(1)
        XCTAssertNil(history.openMenu())
        history.copySeries("shipment")
        XCTAssertNotNil(history.openMenu())
    }

    @MainActor
    func testUnavailableAndEditedSamplesCannotQualify() throws {
        let history = try makeHistory()
        let ids = history.copySeries("order")
        // A locked or deleted row resolves to nil when opening the menu.
        history.items[ids[0]] = nil
        XCTAssertNil(history.openMenu())
        history.items[ids[1]] = "Your order reference is #200"
        let fourth = history.copy("Your order reference is #104")
        XCTAssertNil(history.openMenu())
        let fifth = history.copy("Your order reference is #105")
        XCTAssertEqual(history.openMenu(), [fifth, fourth, ids[2]])
    }

    @MainActor
    func testOldExamplesExpireEvenWithoutNewCopies() throws {
        let history = try makeHistory()
        history.copySeries("order")
        history.now.addTimeInterval(14 * 86_400 + 1)
        XCTAssertNil(history.openMenu())
        history.copy("Your order reference is #104")
        XCTAssertNil(history.openMenu())
    }

    @MainActor
    func testLegacyPlaintextIsRemovedAndDismissalIsRespected() throws {
        let history = try makeHistory()
        let until = history.now.addingTimeInterval(600)
        let suppression = try JSONEncoder().encode(["oldPattern": until])
        history.defaults.set(suppression, forKey: "templateDetectorSuppressed.v1")
        history.defaults.set("old example", forKey: "templateDetectorStore.v1")
        history.defaults.set("old example", forKey: "templateDetectorPending.v1")
        history.restart()
        XCTAssertNil(history.defaults.object(forKey: "templateDetectorStore.v1"))
        XCTAssertNil(history.defaults.object(forKey: "templateDetectorPending.v1"))
        history.copySeries("order")
        XCTAssertNil(history.openMenu())
        history.now = until
        history.copySeries("shipment")
        let data = try XCTUnwrap(history.defaults.data(forKey: "templateDetector.v2"))
        XCTAssertFalse(String(decoding: data, as: UTF8.self).contains("shipment"))
        XCTAssertEqual(history.openMenu()?.count, 3)
    }
}
