import CoreGraphics
import XCTest
@testable import Clippy

final class DetectionRegression: XCTestCase {
    func testIssue12TurkishIDChecksums() {
        // Negative, positive, zero and negative-multiple-of-ten differences.
        for value in ["19191909122", "10000000078", "17000000008", "19080000008", "100 000 000 78"] {
            let text = "TCKN \(value)."
            let expected = [SensitiveHit(kind: .tcKimlik, snippet: value)]
            XCTAssertEqual(SensitiveDataDetector.scan(text), expected, value)
            XCTAssertEqual(OCRLinkDetector.detect(in: text).sensitiveHits, expected, value)
        }
        // Wrong last digit, wrong tenth digit, leading zero and a longer number.
        for value in ["19191909123", "19191909133", "00000000000", "019191909122"] {
            XCTAssertTrue(SensitiveDataDetector.scan(value).isEmpty, value)
        }
    }

    func testIBANExcludesTrailingCurrencyAndPreservesOriginalCase() {
        let iban = "GB82 WEST 1234 5698 7654 32"
        for value in [iban, iban.lowercased()] {
            XCTAssertEqual(SensitiveDataDetector.scan("\(value) EUR"),
                           [SensitiveHit(kind: .iban, snippet: value)])
        }
        XCTAssertTrue(SensitiveDataDetector.scan("GB82 WEST 1234 5698 7654 33").isEmpty)
    }

    func testCardExcludesExpiryAndRejectsAllZeros() {
        let card = "4242 4242 4242 4242"
        XCTAssertEqual(SensitiveDataDetector.scan("\(card) 12/30"),
                       [SensitiveHit(kind: .creditCard, snippet: card)])
        XCTAssertTrue(SensitiveDataDetector.scan("0000000000000000").isEmpty)
    }

    func testPrefixedAPIKeyInsideAssignmentHasOneCover() {
        let text = "api_key = sk-" + String(repeating: "x", count: 24)
        XCTAssertEqual(SensitiveDataDetector.scan(text), [SensitiveHit(kind: .apiKey, snippet: text)])
        XCTAssertEqual(SensitiveScanner.matches(in: text).map(\.1), [text.startIndex..<text.endIndex])
    }

    func testLinkPreviewLimitDoesNotTruncateSensitiveScan() {
        let text = String(repeating: "a", count: 2010) + " 19191909122"
        let links = OCRLinkDetector.detect(in: text, linkLimit: 2000)
        XCTAssertEqual(links.sensitiveHits, [SensitiveHit(kind: .tcKimlik, snippet: "19191909122")])
    }

    func testRepeatedEmailHasOneBadgeAndTwoDistinctCovers() {
        let email = "demo@example.org"
        let line = "📎 \(email), \(email)"
        XCTAssertEqual(OCRLinkDetector.detect(in: line).emails, [email])
        let matches = SensitiveScanner.matches(in: line)
        XCTAssertEqual(matches.map(\.0), [.email, .email])
        XCTAssertEqual(matches.map(\.1), line.ranges(of: email))
    }

    func testRepeatedTurkishIDHasOneBadgeAndTwoDistinctCovers() {
        let id = "19191909122"
        let line = "\(id), \(id)"
        XCTAssertEqual(OCRLinkDetector.detect(in: line).sensitiveHits,
                       [SensitiveHit(kind: .tcKimlik, snippet: id)])
        let matches = SensitiveScanner.matches(in: line)
        XCTAssertEqual(matches.map(\.0), [.sensitive(.tcKimlik), .sensitive(.tcKimlik)])
        XCTAssertEqual(matches.map(\.1), line.ranges(of: id))
    }

    func testSingleFindingInEachSupportedCategoryCanBeCovered() {
        let cases: [(String, SensitiveFinding.Kind)] = [
            ("demo@example.org", .email),
            ("+1 (202) 555-0142", .phone),
            ("19191909122", .sensitive(.tcKimlik)),
            ("4242 4242 4242 4242", .sensitive(.creditCard)),
            ("GB82 WEST 1234 5698 7654 32", .sensitive(.iban)),
            ("sk-" + String(repeating: "x", count: 24), .sensitive(.apiKey))
        ]
        for (line, kind) in cases {
            let matches = SensitiveScanner.matches(in: line)
            XCTAssertEqual(matches.map(\.0), [kind], line)
            XCTAssertEqual(matches.map(\.1), [line.startIndex..<line.endIndex], line)
        }
    }

    func testMovingResizingOrUndoingCoversRestoresWarnings() {
        let left = CGRect(x: 10, y: 10, width: 80, height: 18)
        let right = left.offsetBy(dx: 100, dy: 0)
        let findings = [left, right].map { SensitiveFinding(kind: .email, text: "demo@example.org", rect: $0) }
        XCTAssertTrue(SensitiveScanner.uncovered(findings, by: [left, right]).isEmpty)
        XCTAssertEqual(SensitiveScanner.uncovered(findings, by: [left]), [findings[1]])
        XCTAssertEqual(SensitiveScanner.uncovered(findings, by: [left.offsetBy(dx: 1, dy: 0), right]),
                       [findings[0]])
        XCTAssertEqual(SensitiveScanner.uncovered(findings, by: [left, right.insetBy(dx: 1, dy: 1)]),
                       [findings[1]])
        XCTAssertEqual(SensitiveScanner.uncovered(findings, by: []), findings)
    }

    func testOverlappingPassesCoverBothBoxesAndPreferValidatedID() {
        let phone = SensitiveFinding(kind: .phone, text: "191 919 091 22",
                                     rect: CGRect(x: 20, y: 40, width: 110, height: 20))
        let id = SensitiveFinding(kind: .sensitive(.tcKimlik), text: "19191909122",
                                  rect: CGRect(x: 24, y: 38, width: 108, height: 20))
        let expected = SensitiveFinding(kind: id.kind, text: id.text, rect: phone.rect.union(id.rect))
        for (first, second) in [(phone, id), (id, phone)] {
            var findings = [first]
            SensitiveScanner.merge([second], into: &findings)
            XCTAssertEqual(findings, [expected])
        }
    }

    func testRepeatedValuesInAdjacentColumnsAndRowsSurviveBothPasses() {
        let first = CGRect(x: 100, y: 60, width: 100, height: 20)
        let right = first.offsetBy(dx: 98, dy: 0)
        let below = first.offsetBy(dx: 0, dy: 18)
        func email(_ rect: CGRect) -> SensitiveFinding {
            SensitiveFinding(kind: .email, text: "demo@example.org", rect: rect)
        }
        var findings = [email(first)]
        SensitiveScanner.merge([email(right), email(below)], into: &findings)
        XCTAssertEqual(findings.count, 3)
        let shifted = right.offsetBy(dx: -2, dy: 1)
        SensitiveScanner.merge([email(shifted), email(below), email(first)], into: &findings)
        XCTAssertEqual(findings, [email(first), email(right.union(shifted)), email(below)])
    }

    func testDetailRegionsPreserveCropOffsetAndPrioritizeSmallText() {
        let frame = CGRect(x: 120, y: 80, width: 2200, height: 480)
        let heading = CGRect(x: 1100, y: 90, width: 200, height: 40)
        XCTAssertTrue(SensitiveScanRegions.tiles(in: frame, lines: [heading]).isEmpty)
        let left = CGRect(x: 130, y: 110, width: 360, height: 10)
        let center = CGRect(x: 1170, y: 210, width: 70, height: 10)
        let right = CGRect(x: 2040, y: 550, width: 270, height: 10)
        let regions = SensitiveScanRegions.tiles(in: frame, lines: [heading, center, left, right])
        XCTAssertEqual(regions.count, 2)
        XCTAssertTrue(regions.allSatisfy { frame.contains($0.rect) && $0.magnification > 1 })
        XCTAssertTrue(regions.allSatisfy { $0.rect.height <= 30 })
        for line in [left, right] {
            XCTAssertTrue(regions.contains { $0.rect.contains(line) })
        }
    }

    func testLongMissedLineGetsOverlappingDetailRegions() {
        let frame = CGRect(x: 0, y: 0, width: 2100, height: 1000)
        let line = CGRect(x: 150, y: 400, width: 1680, height: 12)
        let regions = SensitiveScanRegions.tiles(in: frame, lines: [line])
        XCTAssertEqual(regions.count, 2)
        guard regions.count == 2 else { return }
        XCTAssertTrue(regions[0].rect.intersects(regions[1].rect))
        XCTAssertTrue(regions[0].rect.union(regions[1].rect).contains(line))
    }

    func testCancelledScanStopsBeforeRecognition() async throws {
        let context = try XCTUnwrap(CGContext(
            data: nil, width: 16, height: 16, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue
        ))
        let image = try XCTUnwrap(context.makeImage())
        let task = Task {
            // Cancel from inside this task so the check cannot race its start.
            withUnsafeCurrentTask { $0?.cancel() }
            return try SensitiveScanner.scan(cgImage: image, size: CGSize(width: 16, height: 16),
                                             primaryHint: "en")
        }
        do {
            _ = try await task.value
            XCTFail("An interrupted scan must not look like a clean image")
        } catch is CancellationError {
            // Expected. Any other error propagates to XCTest.
        }
    }
}
