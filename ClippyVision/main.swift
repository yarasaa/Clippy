import Foundation

/// Each request has its own connection. Invalidating a cancelled editor
/// scan also stops any subsequent detail passes for the previous image.
final class Service: NSObject, VisionService {
    private var work: Task<Void, Never>?

    func cancel() { work?.cancel() }

    func scan(_ image: Data, width: Double, height: Double, hint: String,
              reply: @escaping (Data?) -> Void) {
        work = Task.detached(priority: .utility) {
            let result: Data? = autoreleasepool {
                guard let pixels = VisionInput.decode(image, history: false) else { return nil }
                let size = CGSize(width: width, height: height)
                guard let findings = try? SensitiveScanner.scan(cgImage: pixels, size: size, primaryHint: hint) else {
                    return nil
                }
                return try? JSONEncoder().encode(findings)
            }
            reply(result)
        }
    }

    func textBoxes(_ image: Data, reply: @escaping (Data?) -> Void) {
        work = Task.detached(priority: .userInitiated) {
            let result: Data? = autoreleasepool {
                guard !Task.isCancelled, let boxes = VisionInput.textBoxes(image) else { return nil }
                return try? JSONEncoder().encode(boxes)
            }
            reply(result)
        }
    }

    func recognize(_ image: Data, mode: VisionMode, hint: String, reply: @escaping (String?) -> Void) {
        work = Task.detached(priority: mode == .history ? .utility : .userInitiated) {
            let result: String? = autoreleasepool {
                guard !Task.isCancelled else { return nil }
                return VisionInput.text(image, mode: mode, hint: hint)
            }
            reply(result)
        }
    }
}

final class ListenerDelegate: NSObject, NSXPCListenerDelegate {
    // XPC can leave the Vision model resident for minutes after the last
    // request. Keep it warm for a burst, then exit only after every client
    // has invalidated its connection. New connections disarm the old timer.
    private let lifecycle = DispatchQueue(label: "ClippyVision.lifecycle")
    private var clients = 0
    private var generation = 0

    private func disconnected() {
        lifecycle.async {
            self.clients -= 1
            guard self.clients == 0 else { return }
            let ticket = self.generation
            self.lifecycle.asyncAfter(deadline: .now() + 12) {
                guard self.clients == 0, self.generation == ticket else { return }
                exit(EXIT_SUCCESS)
            }
        }
    }

    func listener(_ listener: NSXPCListener, shouldAcceptNewConnection connection: NSXPCConnection) -> Bool {
        lifecycle.sync {
            clients += 1
            generation += 1
        }
        let service = Service()
        connection.exportedInterface = NSXPCInterface(with: VisionService.self)
        connection.exportedObject = service
        connection.invalidationHandler = {
            service.cancel()
            self.disconnected()
        }
        connection.resume()
        return true
    }
}

let delegate = ListenerDelegate()
let listener = NSXPCListener.service()
listener.delegate = delegate
listener.resume()
