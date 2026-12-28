//
//  SensitiveScanner.swift
//  Clippy
//
//  Finds the things in a picture you probably didn't mean to share, and
//  says exactly where they are.
//
//  Clippy already reads every image and already validates card numbers,
//  IBANs and national IDs against their real checksums. The screenshot
//  editor knew about none of it — it was a blind canvas, so covering a
//  leaked token meant noticing it yourself and dragging a box over it.
//  Not noticing is the actual failure mode.
//
//  This finds them and stops there. Nothing here changes a single pixel;
//  what to do about a finding is the user's call.
//

import AppKit
import Vision

nonisolated struct SensitiveFinding: Identifiable, Equatable, Codable {
    enum Kind: Equatable, Codable {
        case sensitive(SensitiveHit.Kind)   // checksum-validated: card, IBAN, ID, API key
        case email
        case phone

        var label: String {
            switch self {
            case .sensitive(let k): return k.displayLabel
            case .email:            return "Email"
            case .phone:            return "Phone"
            }
        }

        var iconName: String {
            switch self {
            case .sensitive(let k): return k.iconName
            case .email:            return "envelope"
            case .phone:            return "phone"
            }
        }
    }

    private enum CodingKeys: CodingKey { case kind, text, rect }
    let id = UUID()
    let kind: Kind
    /// What was matched. Shown in the review list so a finding can be
    /// judged without hunting for it in the picture.
    let text: String
    /// Where it sits, in image POINTS with a top-left origin — the space
    /// annotations already live in, so a finding can become a redaction
    /// rect without any further conversion.
    let rect: CGRect

    static func == (lhs: SensitiveFinding, rhs: SensitiveFinding) -> Bool {
        lhs.kind == rhs.kind && lhs.text == rhs.text && lhs.rect == rhs.rect
    }
}

nonisolated enum SensitiveScanner {
    enum ScanError: Error { case missingResults }

    static func uncovered(_ findings: [SensitiveFinding], by covers: [CGRect]) -> [SensitiveFinding] {
        findings.filter { finding in !covers.contains { $0.contains(finding.rect) } }
    }

    static func matches(in line: String) -> [(SensitiveFinding.Kind, Range<String.Index>)] {
        let sensitive = SensitiveDataDetector.occurrences(in: line)
        var matches: [(SensitiveFinding.Kind, Range<String.Index>)] = sensitive.map {
            (.sensitive($0.hit.kind), $0.range)
        }
        guard line.contains("@") || line.contains(where: \.isNumber) else { return matches }
        for match in OCRLinkDetector.matches(in: line) {
            guard let range = Range(match.range, in: line),
                  !sensitive.contains(where: { $0.range.overlaps(range) }) else { continue }
            if match.resultType == .link, match.url?.scheme == "mailto" {
                matches.append((.email, range))
            } else if match.resultType == .phoneNumber,
                      OCRLinkDetector.isPlausiblePhone(match: match, in: line) {
                matches.append((.phone, range))
            }
        }
        return matches
    }

    private struct Pass {
        var findings: [SensitiveFinding] = []
        var recognized: [CGRect] = []
        var uncertainNumber = false
    }

    /// The editor only runs detail passes for missed small lines or a
    /// possible OCR error. Keep at most one enlarged bitmap alive at once.
    static func scan(cgImage: CGImage, size: CGSize, primaryHint: String) throws -> [SensitiveFinding] {
        try Task.checkCancellation()
        let plan = SensitiveScanRegions(image: cgImage)
        func scanRegion(_ region: SensitiveScanRegions.Region) throws -> Pass {
            try Task.checkCancellation()
            return try autoreleasepool {
                try recognize(cgImage, region: region, primaryHint: primaryHint)
            }
        }

        let first = try scanRegion(plan.primary)
        var findings = first.findings
        for region in plan.details(recognized: first.recognized, uncertainNumber: first.uncertainNumber) {
            let detail = try scanRegion(region)
            merge(detail.findings, into: &findings)
        }
        try Task.checkCancellation()
        let scale = CGAffineTransform(scaleX: size.width / CGFloat(cgImage.width),
                                      y: size.height / CGFloat(cgImage.height))
        let bounds = CGRect(origin: .zero, size: size)
        let rects = findings.map { $0.rect.applying(scale) }
        return zip(findings, rects).map { finding, rect in
            SensitiveFinding(kind: finding.kind, text: finding.text,
                             rect: padded(rect, among: rects).intersection(bounds))
        }
    }

    /// Limit extra padding in narrow gaps. Keep the minimum overhang even
    /// if boxes touch: leaving a visible digit would defeat the cover.
    private static func padded(_ rect: CGRect, among rects: [CGRect]) -> CGRect {
        let dx = min(8, max(3, rect.height * 0.32))
        let dy = min(4, max(1.5, rect.height * 0.15))
        // Bound pairwise comparisons in large tables of sensitive data.
        guard rects.count <= 100, dx > 3 || dy > 1.5 else {
            return rect.insetBy(dx: -dx, dy: -dy)
        }
        var left = dx, right = dx, top = dy, bottom = dy
        for other in rects {
            if other.minY < rect.maxY, other.maxY > rect.minY {
                if other.maxX < rect.minX { left = max(3, min(left, (rect.minX - other.maxX) * 0.45)) }
                if other.minX > rect.maxX { right = max(3, min(right, (other.minX - rect.maxX) * 0.45)) }
            }
            if other.minX < rect.maxX, other.maxX > rect.minX {
                if other.maxY < rect.minY { top = max(1.5, min(top, (rect.minY - other.maxY) * 0.45)) }
                if other.minY > rect.maxY { bottom = max(1.5, min(bottom, (other.minY - rect.maxY) * 0.45)) }
            }
        }
        return CGRect(x: rect.minX - left, y: rect.minY - top,
                      width: rect.width + left + right, height: rect.height + top + bottom)
    }

    /// Compare against earlier passes only. Two identical values at
    /// different positions on the same line must remain separate.
    static func merge(_ batch: [SensitiveFinding], into findings: inout [SensitiveFinding]) {
        let prior = findings.indices
        guard !prior.isEmpty else { findings = batch; return }
        for hit in batch {
            let rect = hit.rect
            if let i = prior.first(where: { index in
                let other = findings[index].rect
                let overlap = rect.intersection(other)
                return !overlap.isNull &&
                    overlap.height > min(other.height, rect.height) * 0.6 &&
                    overlap.width > max(other.width, rect.width) * 0.6
            }) {
                let current = findings[i]
                let preferred = current.kind == .phone ? hit : current
                findings[i] = SensitiveFinding(kind: preferred.kind, text: preferred.text,
                                               rect: rect.union(current.rect))
            } else {
                findings.append(hit)
            }
        }
    }

    private static func enlarged(_ image: CGImage, by factor: Int) -> CGImage? {
        let width = image.width * factor, height = image.height * factor
        guard let context = CGContext(data: nil, width: width, height: height,
                                      bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        return context.makeImage()
    }

    private static func recognize(_ source: CGImage, region: SensitiveScanRegions.Region,
                                  primaryHint: String) throws -> Pass {
        let frame = region.rect
        let bounds = CGRect(x: 0, y: 0, width: source.width, height: source.height)
        guard let crop = frame == bounds ? source : source.cropping(to: frame) else {
            throw ScanError.missingResults
        }
        let cgImage = region.magnification > 1
            ? (enlarged(crop, by: region.magnification) ?? crop) : crop
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        if #available(macOS 13.0, *) {
            request.automaticallyDetectsLanguage = true
        } else {
            request.recognitionLanguages = VisionOCR.curatedLanguageList(primaryHint: primaryHint)
        }
        try VNImageRequestHandler(cgImage: cgImage, options: [:]).perform([request])
        guard let observations = request.results else { throw ScanError.missingResults }

        // Vision normalizes against the crop, even when enlarged.
        func pixels(_ normalized: CGRect) -> CGRect {
            CGRect(x: frame.minX + normalized.minX * frame.width,
                   y: frame.minY + (1 - normalized.maxY) * frame.height,
                   width: normalized.width * frame.width, height: normalized.height * frame.height)
        }

        var pass = Pass()
        for observation in observations {
            try Task.checkCancellation()
            guard let candidate = observation.topCandidates(1).first else { continue }
            let line = candidate.string
            guard !line.isEmpty else { continue }

            pass.recognized.append(pixels(observation.boundingBox))
            let hits = matches(in: line)
            if !pass.uncertainNumber, line.contains(where: \.isNumber) {
                pass.uncertainNumber = line.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).contains { word in
                    word.count >= 9 && word.contains(where: \.isLetter) &&
                        word.filter(\.isNumber).count >= word.count - 1 &&
                        !hits.contains { $0.1.contains(word.startIndex) }
                }
            }
            for (kind, range) in hits {
                // If Vision can't locate a substring, cover its whole line.
                let box = try? candidate.boundingBox(for: range)
                let normalized = box?.boundingBox ?? observation.boundingBox
                pass.findings.append(SensitiveFinding(kind: kind, text: String(line[range]),
                                                      rect: pixels(normalized)))
            }
        }
        return pass
    }
}
