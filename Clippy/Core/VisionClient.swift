import Foundation
import ImageIO
import UniformTypeIdentifiers
import os

/// Keep the Vision model out of the menu bar process. Each call owns its
/// connection, so cancelling one crop doesn't invalidate another request.
/// The app-scoped service can exit when it has no outstanding requests.
nonisolated enum VisionClient {
    enum Failure: Error { case unavailable, invalidResponse }

    private static let log = Logger(subsystem: "com.yarasa.Clippy", category: "VisionClient")

    /// The service exits 12 s after its last client leaves, so a request can
    /// land just as it goes away. launchd starts a fresh instance for a new
    /// connection — one retry covers that before anything falls back to
    /// running Vision inside the menu bar process.
    private static func requestWithRetry<T: Sendable>(
        _ send: (VisionService, @escaping (T?) -> Void) -> Void
    ) async throws -> T {
        do {
            return try await request(send)
        } catch let error where shouldRetry(error) {
            log.notice("Vision service request failed, retrying once: \(error.localizedDescription, privacy: .public)")
            return try await request(send)
        }
    }

    private static func shouldRetry(_ error: Error) -> Bool {
        if error is CancellationError { return false }
        // The service answered but couldn't read the image; asking again won't help.
        if let failure = error as? Failure, failure == .invalidResponse { return false }
        return true
    }

    private static func logFallback(_ what: StaticString, _ error: Error) {
        log.error("Vision service unavailable, running \(String(describing: what), privacy: .public) in-process: \(error.localizedDescription, privacy: .public)")
    }

    // Cancellation can race a reply. NSXPCConnection serializes its
    // handlers and allows invalidate() from another queue.
    private struct Cancellation: @unchecked Sendable {
        let connection: NSXPCConnection
        func cancel() { connection.invalidate() }
    }

    private static func request<T: Sendable>(
        _ send: (VisionService, @escaping (T?) -> Void) -> Void
    ) async throws -> T {
        try Task.checkCancellation()
        guard let identifier = Bundle.main.bundleIdentifier else { throw Failure.unavailable }
        let connection = NSXPCConnection(serviceName: identifier + ".Vision")
        connection.remoteObjectInterface = NSXPCInterface(with: VisionService.self)
        connection.activate()
        let cancellation = Cancellation(connection: connection)
        defer { connection.invalidate() }
        return try await withTaskCancellationHandler {
            try Task.checkCancellation()
            return try await withCheckedThrowingContinuation { continuation in
                let proxy = connection.remoteObjectProxyWithErrorHandler { error in
                    continuation.resume(throwing: error)
                }
                guard let service = proxy as? VisionService else {
                    continuation.resume(throwing: Failure.unavailable)
                    return
                }
                send(service) { value in
                    if let value { continuation.resume(returning: value) }
                    else { continuation.resume(throwing: Failure.invalidResponse) }
                }
            }
        } onCancel: {
            cancellation.cancel()
        }
    }

    // A lossless representation preserves tiny digits and the editor's pixel
    // coordinates. No temp files or image paths are passed to the service.
    private static func encode(_ image: CGImage) throws -> Data {
        try autoreleasepool {
            let data = NSMutableData()
            guard let destination = CGImageDestinationCreateWithData(
                data, UTType.png.identifier as CFString, 1, nil
            ) else { throw Failure.unavailable }
            CGImageDestinationAddImage(destination, image, nil)
            guard CGImageDestinationFinalize(destination) else { throw Failure.unavailable }
            return data as Data
        }
    }

    static func remoteScan(_ image: CGImage, size: CGSize, hint: String) async throws -> [SensitiveFinding] {
        try Task.checkCancellation()
        let data = try encode(image)
        let response: Data = try await requestWithRetry { service, reply in
            service.scan(data, width: size.width, height: size.height, hint: hint, reply: reply)
        }
        return try JSONDecoder().decode([SensitiveFinding].self, from: response)
    }

    static func scan(_ image: CGImage, size: CGSize, hint: String) async throws -> [SensitiveFinding] {
        do {
            return try await remoteScan(image, size: size, hint: hint)
        } catch {
            // Losing the service must never be interpreted as a safe image.
            try Task.checkCancellation()
            logFallback("sensitive scan", error)
            return try SensitiveScanner.scan(cgImage: image, size: size, primaryHint: hint)
        }
    }

    static func remoteText(_ data: Data, mode: VisionMode, hint: String) async throws -> String {
        try await requestWithRetry { service, reply in
            service.recognize(data, mode: mode, hint: hint, reply: reply)
        }
    }

    @concurrent static func fileText(_ url: URL, mode: VisionMode, hint: String) async -> String {
        guard !Task.isCancelled, let data = try? Data(contentsOf: url) else { return "" }
        do {
            return try await remoteText(data, mode: mode, hint: hint)
        } catch {
            guard !Task.isCancelled else { return "" }
            logFallback("file OCR", error)
            return autoreleasepool { VisionInput.text(data, mode: mode, hint: hint) ?? "" }
        }
    }

    static func text(_ image: CGImage, hint: String) async -> String {
        do {
            return try await remoteText(encode(image), mode: .screenshot, hint: hint)
        } catch {
            guard !Task.isCancelled else { return "" }
            logFallback("screenshot OCR", error)
            return VisionOCR.recognizeText(in: image, primaryHint: hint)
        }
    }
}

// MARK: - Text boxes for the editor's text blur / text erase

extension VisionClient {
    static func remoteTextBoxes(_ image: CGImage) async throws -> [CGRect] {
        try Task.checkCancellation()
        let data = try encode(image)
        let response: Data = try await requestWithRetry { service, reply in
            service.textBoxes(data, reply: reply)
        }
        return try JSONDecoder().decode([CGRect].self, from: response)
    }

    /// Runs off the main actor. Falls back to in-process Vision only if the
    /// service can't be reached even after a retry.
    @concurrent static func textBoxes(_ image: CGImage) async -> [CGRect] {
        do {
            return try await remoteTextBoxes(image)
        } catch {
            guard !Task.isCancelled else { return [] }
            logFallback("text box detection", error)
            return VisionInput.textBoxes(in: image)
        }
    }
}
