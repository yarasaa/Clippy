import CoreGraphics
import Foundation

/// Vision can miss a short line surrounded by empty space. Locate text-sized
/// horizontal runs before OCR, including regions where Vision finds no words.
/// All rectangles here use original pixels, with the origin at the top left.
nonisolated struct SensitiveScanRegions {
    struct Region {
        let rect: CGRect
        let magnification: Int
    }

    let primary: Region
    private let lines: [CGRect]

    init(image: CGImage) {
        let bounds = CGRect(x: 0, y: 0, width: image.width, height: image.height)
        guard let layout = Self.layout(image), !layout.lines.isEmpty else {
            primary = Region(rect: bounds, magnification: 1)
            lines = []
            return
        }

        // Only remove uniform borders. Retain context on each side and
        // avoid changing the scale of already compact captures.
        let content = layout.content.insetBy(dx: -64, dy: -48).integral.intersection(bounds)
        let frame = bounds.height > 480 && content.width * content.height < bounds.width * bounds.height * 0.6
            ? content : bounds
        let smallest = layout.lines.map(\.height).min() ?? .infinity
        let scale: Int
        if smallest < 8, frame.width <= 720, frame.height <= 300 {
            scale = 3
        } else if smallest <= 16, frame.width <= 1100, frame.height <= 512 {
            scale = 2
        } else {
            scale = 1
        }
        primary = Region(rect: frame, magnification: scale)
        lines = layout.lines
    }

    /// Only revisit places where the first pass missed small text.
    /// Reading a whole document again is expensive even when tiled.
    func details(recognized: [CGRect], uncertainNumber: Bool) -> [Region] {
        let frame = primary.rect
        if frame.width > 1500 || frame.height > 800 {
            let missed = lines.filter { line in
                !recognized.contains { box in
                    box.minY <= line.maxY && box.maxY >= line.minY &&
                        box.minX < line.maxX && box.maxX > line.minX
                }
            }
            return Self.tiles(in: frame, lines: missed)
        }

        // Very small digits can look like letters. Retry once at a different
        // resolution without guessing digits or relaxing any checksum.
        guard uncertainNumber, frame.width <= 1400, frame.height <= 512,
              frame.width * frame.height <= 450_000 else { return [] }
        let scale = primary.magnification == 2 ? 1 : 2
        return [Region(rect: frame, magnification: scale)]
    }

    private static func layout(_ image: CGImage) -> (content: CGRect, lines: [CGRect])? {
        // Bound the preview independently of the input resolution. Use
        // all color channels to identify empty margins.
        let ratio = min(1, 1280 / CGFloat(max(image.width, image.height)))
        let w = Int((CGFloat(image.width) * ratio).rounded(.up))
        let h = Int((CGFloat(image.height) * ratio).rounded(.up))
        // Keep native BGRA screenshots and RGBA bitmaps in their original
        // channel order to avoid a full-resolution conversion buffer.
        let isBGRA = image.bitmapInfo.contains(.byteOrder32Little) &&
            (image.alphaInfo == .premultipliedFirst || image.alphaInfo == .noneSkipFirst)
        let format = isBGRA
            ? CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
            : CGImageAlphaInfo.premultipliedLast.rawValue
        guard w >= 16, h >= 4,
              let context = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8,
                                      bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: format),
              let data = context.data?.assumingMemoryBound(to: UInt32.self) else { return nil }
        context.interpolationQuality = .low
        context.setBlendMode(.copy)
        context.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        let transform = CGAffineTransform(scaleX: CGFloat(image.width) / CGFloat(w),
                                          y: CGFloat(image.height) / CGFloat(h))
        let background = data[0]
        let stride = context.bytesPerRow / MemoryLayout<UInt32>.stride
        var content = CGRect.null
        var lines: [CGRect] = []
        var run = CGRect.null
        for y in 0..<h {
            let row = data.advanced(by: y * stride)
            var start = w, end = 0, changes = 0
            var left = w, right = 0
            var previous = row[0]
            for x in 0..<w {
                let value = row[x]
                if value != background {
                    start = min(start, x)
                    end = x + 1
                }
                // Count transitions between coarse color levels, ignoring
                // small variations in the low bits of each channel.
                if (value ^ previous) & 0xE0E0E0E0 != 0 {
                    if changes == 0 { left = x }
                    right = x + 1
                    changes += 1
                }
                previous = value
            }
            let band = CGRect(x: start, y: y, width: max(0, end - start), height: 1)
            if end > start { content = content.union(band) }
            if changes >= 6 {
                run = run.union(CGRect(x: left, y: y, width: right - left, height: 1))
            } else if !run.isNull {
                if run.height >= 3 { lines.append(run.applying(transform)) }
                run = .null
            }
        }
        if !run.isNull, run.height >= 3 { lines.append(run.applying(transform)) }
        return (content.applying(transform), lines)
    }

    /// Keep retries local to missed lines. Re-reading a full column of
    /// already recognized text can be as expensive as the original pass.
    /// Long lines are split into overlapping regions to avoid cutting words.
    static func tiles(in frame: CGRect, lines: [CGRect]) -> [Region] {
        let maxWidth: CGFloat = 1000
        let small = lines.filter { $0.height < max(16, frame.height * 0.014) }
        // Prefer the smallest writing. Favor longer runs for equal heights.
        let ranked = small.sorted {
            $0.height == $1.height ? $0.width > $1.width : $0.height < $1.height
        }
        var result: [Region] = []
        for line in ranked {
            let area = line.insetBy(dx: -32, dy: -8).integral.intersection(frame)
            guard !area.isEmpty, !result.contains(where: { $0.rect.contains(line) }) else { continue }
            let width = min(area.width, maxWidth)
            let sections = 1 + Int(ceil((area.width - width) / (width * 0.8)))
            for index in 0..<sections {
                let offset = (area.width - width) * CGFloat(index) / CGFloat(max(1, sections - 1))
                let rect = CGRect(x: area.minX + offset.rounded(), y: area.minY,
                                  width: width, height: area.height)
                result.append(Region(rect: rect, magnification: line.height <= 14 ? 2 : 1))
                if result.count == 2 { return result }
            }
        }
        return result
    }
}
