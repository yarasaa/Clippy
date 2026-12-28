import AppKit
import CoreText
import XCTest
@testable import Clippy

final class VisionRegression: XCTestCase {
    @MainActor
    private func emailImage(size: CGSize) -> CGImage {
        let sample = "demo@example.org, demo@example.org"
        let context = CGContext(data: nil, width: Int(size.width), height: Int(size.height),
                                bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.fill(CGRect(origin: .zero, size: size))
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedSystemFont(ofSize: 50, weight: .regular),
            .foregroundColor: NSColor.black
        ]
        for (index, text) in ["Project notes", sample].enumerated() {
            let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attributes))
            context.textPosition = CGPoint(x: 48, y: 165 - index * 100)
            CTLineDraw(line, context)
        }
        return context.makeImage()!
    }

    @MainActor
    func testEmbeddedVisionServiceMatchesEditorAndHistoryOCR() async throws {
        let size = CGSize(width: 1360, height: 260)
        let image = emailImage(size: size)
        let findings = try await VisionClient.remoteScan(image, size: size, hint: "en")
        XCTAssertEqual(findings.filter { $0.kind == .email }.count, 2)
        XCTAssertEqual(findings, try SensitiveScanner.scan(cgImage: image, size: size, primaryHint: "en"))
        let jpeg = try XCTUnwrap(NSImage(cgImage: image, size: size).storageJPEGData())
        let text = try await VisionClient.remoteText(jpeg, mode: .history, hint: "en")
        XCTAssertEqual(text.filter { $0 == "@" }.count, 2)
        let pixels = try XCTUnwrap(VisionInput.decode(jpeg, history: true))
        XCTAssertEqual(text, VisionOCR.recognizeText(in: pixels, primaryHint: "en"))
        let manual = try await VisionClient.remoteText(jpeg, mode: .manual, hint: "en")
        XCTAssertEqual(manual, VisionOCR.manualText(in: pixels, primaryHint: "en"))
        do {
            _ = try await VisionClient.remoteText(Data(), mode: .history, hint: "en")
            XCTFail("A decode failure must not be reported as an empty successful scan")
        } catch VisionClient.Failure.invalidResponse { }
    }

    @MainActor
    func testCancellingEditorScanDoesNotCancelHistory() async throws {
        let size = CGSize(width: 1360, height: 260)
        let image = emailImage(size: size)
        let jpeg = try XCTUnwrap(NSImage(cgImage: image, size: size).storageJPEGData())
        let scan = Task.detached { try await VisionClient.scan(image, size: size, hint: "en") }
        async let history = VisionClient.remoteText(jpeg, mode: .history, hint: "en")
        try await Task.sleep(for: .milliseconds(15))
        scan.cancel()
        _ = await scan.result
        let text = try await history
        XCTAssertEqual(text.filter { $0 == "@" }.count, 2)
    }

    @MainActor
    func testTwoEmailOccurrencesAreBothCoveredInRenderedOCR() throws {
        let size = CGSize(width: 1360, height: 260)
        let image = emailImage(size: size)
        let findings = try SensitiveScanner.scan(cgImage: image, size: size, primaryHint: "en")
            .filter { $0.kind == .email }.sorted { $0.rect.minX < $1.rect.minX }
        XCTAssertEqual(findings.count, 2)
        guard findings.count == 2 else { return }
        XCTAssertLessThan(findings[0].rect.maxX, findings[1].rect.minX)
        let source = NSImage(cgImage: image, size: size)
        for count in 0...2 {
            let result = try XCTUnwrap(ScreenshotEditorView.renderAnnotations(
                image: source, covers: findings.prefix(count).map(\.rect), draw: { _, _ in }
            ))
            let text = VisionOCR.recognizeText(in: try XCTUnwrap(result.storageCGImage), primaryHint: "en")
            XCTAssertTrue(text.lowercased().contains("project notes"), text)
            XCTAssertEqual(text.filter { $0 == "@" }.count, 2 - count, text)
            let attachment = XCTAttachment(image: result)
            attachment.name = "Email addresses covered · \(count) of 2"
            attachment.lifetime = .keepAlways
            add(attachment)
        }
    }

    @MainActor
    func testSmallTextInRetinaScreenshotKeepsPositionAfterCropping() async throws {
        let size = CGSize(width: 1440, height: 900)
        let image = try smallTextImage(size: size, scale: 2, lines: ["demo@example.org, info@example.org"],
                                       fontSize: 8, origin: CGPoint(x: 845, y: 625))
        let plan = SensitiveScanRegions(image: image)
        XCTAssertGreaterThan(plan.primary.rect.minX, 0)
        XCTAssertGreaterThan(plan.primary.rect.minY, 0)
        XCTAssertGreaterThan(plan.primary.magnification, 1)
        let hits = try await VisionClient.remoteScan(image, size: size, hint: "en")
            .filter { $0.kind == .email }.sorted { $0.rect.midX < $1.rect.midX }
        XCTAssertEqual(hits.count, 2)
        for (hit, x) in zip(hits, [875, 956]) {
            XCTAssertTrue(hit.rect.contains(CGPoint(x: x, y: 622)), "\(hit.rect)")
            XCTAssertTrue(CGRect(origin: .zero, size: size).contains(hit.rect))
        }
    }

    @MainActor
    func testLargePageOnlyRequestsDetailsForMissedLines() throws {
        let size = CGSize(width: 1440, height: 900)
        let image = try smallTextImage(size: size, scale: 1,
                                       lines: Array(repeating: "info@example.org", count: 40),
                                       fontSize: 8, origin: CGPoint(x: 45, y: 60), lineSpacing: 20)
        let plan = SensitiveScanRegions(image: image)
        XCTAssertTrue(plan.details(recognized: [plan.primary.rect], uncertainNumber: false).isEmpty)
        XCTAssertEqual(plan.details(recognized: [], uncertainNumber: false).count, 2)
    }

    @MainActor
    func testCloseRowsAndTightDigitsKeepBothIDs() async throws {
        let size = CGSize(width: 640, height: 145)
        let ids = ["19191909122", "10000000078"]
        for stacked in [false, true] {
            let image = try smallTextImage(
                size: size, scale: stacked ? 2 : 1, lines: stacked ? ids : [ids.joined(separator: ", ")],
                fontSize: stacked ? 14 : 8, origin: CGPoint(x: 32, y: size.height / 2),
                tracking: stacked ? 0 : -0.055
            )
            let hits = try await VisionClient.remoteScan(image, size: size, hint: "en")
            XCTAssertEqual(hits.count, 2)
            XCTAssertEqual(Set(hits.filter { $0.kind == .sensitive(.tcKimlik) }.map(\.text)), Set(ids))
            XCTAssertTrue(hits.contains { $0.rect.contains(CGPoint(x: 52, y: 70)) })
            let second = stacked ? CGPoint(x: 55, y: 83) : CGPoint(x: 110, y: 70)
            XCTAssertTrue(hits.contains { $0.rect.contains(second) })
        }
    }

    @MainActor
    private func smallTextImage(size: CGSize, scale: CGFloat, lines: [String], fontSize: CGFloat,
                                origin: CGPoint, tracking: CGFloat = 0, lineSpacing: CGFloat? = nil) throws -> CGImage {
        let width = Int(size.width * scale), height = Int(size.height * scale)
        let context = try XCTUnwrap(CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: fontSize * scale), .foregroundColor: NSColor.black,
            .kern: tracking * fontSize * scale
        ]
        for (index, text) in lines.enumerated() {
            let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attributes))
            let baseline = size.height - origin.y - CGFloat(index) * (lineSpacing ?? fontSize * 1.05)
            context.textPosition = CGPoint(x: origin.x * scale, y: floor(baseline * scale))
            CTLineDraw(line, context)
        }
        return try XCTUnwrap(context.makeImage())
    }

    @MainActor
    func testFailedRenderDoesNotReturnOriginal() {
        let original = NSImage(size: .zero)
        XCTAssertNil(ScreenshotEditorView.renderAnnotations(image: original, covers: [], draw: { _, _ in }))
    }
}
