import Foundation
import XCTest
@testable import Clippy

final class OCRSchedulerRegression: XCTestCase {
    @MainActor
    func testBurstSkipsInvalidAndDuplicateJobsAndKeepsNewVersions() async {
        let finished = expectation(description: "Last valid item processed")
        var read: [String] = []
        var saved: [String] = []
        var invalid = Set<String>()
        let queue = AutoOCRQueue { url, hint in
            XCTAssertEqual(hint, "tr")
            let name = url.lastPathComponent
            read.append(name)
            if name == "first" { invalid.insert("deleted") }
            if name == "locked" { invalid.insert(name) }
            return name == "empty" ? "" : name
        }
        let id = UUID()
        for name in ["first", "first", "deleted", "locked", "empty", "edited"] {
            queue.enqueue(itemID: id, imageURL: URL(fileURLWithPath: "/" + name), primaryHint: "tr",
                          isValid: { !invalid.contains(name) }) { text in
                saved.append(text)
                if text == "edited" { finished.fulfill() }
            }
        }
        await fulfillment(of: [finished], timeout: 3)
        XCTAssertEqual(read, ["first", "locked", "empty", "edited"])
        XCTAssertEqual(saved, ["first", "edited"])
    }

    @MainActor
    func testCancellationDiscardsBacklogAndLateResultButAllowsSameItemAfterRestart() async throws {
        let started = expectation(description: "First recognition in progress")
        let finished = expectation(description: "New result received")
        var inFlight: CheckedContinuation<String, Never>?
        var read: [URL] = []
        var saved: [String] = []
        let queue = AutoOCRQueue { url, _ in
            read.append(url)
            if read.count == 1 {
                return await withCheckedContinuation { continuation in
                    inFlight = continuation
                    started.fulfill()
                }
            }
            return "fresh"
        }
        let id = UUID()
        let image = URL(fileURLWithPath: "/first")
        queue.enqueue(itemID: id, imageURL: image, primaryHint: "en",
                      isValid: { true }, onResult: { saved.append($0) })
        queue.enqueue(itemID: UUID(), imageURL: URL(fileURLWithPath: "/waiting"), primaryHint: "en",
                      isValid: { true }, onResult: { saved.append($0) })
        await fulfillment(of: [started], timeout: 3)
        let continuation = try XCTUnwrap(inFlight)
        queue.cancelAll()
        queue.enqueue(itemID: id, imageURL: image, primaryHint: "en", isValid: { true }) { text in
            saved.append(text)
            finished.fulfill()
        }
        continuation.resume(returning: "stale")
        await fulfillment(of: [finished], timeout: 3)
        XCTAssertEqual(read, [image, image])
        XCTAssertEqual(saved, ["fresh"])
    }
}
