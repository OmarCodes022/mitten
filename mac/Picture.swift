import AppKit
import ScreenCaptureKit
import Vision

/// The picture of one window that tells nothing, and the words in it, read on this Mac. Only when the program that starts this has said that the
/// user agreed to it (--pictures). Else macOS might ask, and this never causes a question.
extension RealProgram {
    func picture(in box: CGRect) -> Painted? {
        guard Options.pictures, CGPreflightScreenCaptureAccess() else { return nil }
        _ = CGMainDisplayID()  // a program without windows has no line to the screen until it asks for something, and ends without one
        let done = DispatchSemaphore(value: 0), pid = app.processIdentifier
        nonisolated(unsafe) var out: Painted?
        Task.detached {
            defer { done.signal() }
            func gap(_ b: CGRect) -> CGFloat { abs(b.minX - box.minX) + abs(b.minY - box.minY) + abs(b.width - box.width) + abs(b.height - box.height) }
            guard let all = try? await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true),
                  let window = all.windows.filter({ $0.owningApplication?.processID == pid }).min(by: { gap($0.frame) < gap($1.frame) }), gap(window.frame) < 12 else { return }
            let how = SCStreamConfiguration(), scale = min(2, 2_800 / max(box.width, box.height))
            (how.width, how.height, how.showsCursor, how.ignoreShadowsSingleWindow) = (Int(box.width * scale), Int(box.height * scale), false, true)
            guard let image = try? await SCScreenshotManager.captureImage(contentFilter: SCContentFilter(desktopIndependentWindow: window), configuration: how) else { return }
            out = Self.read(image, box)
        }
        return done.wait(timeout: .now() + 4) == .success ? out : nil
    }
    static func read(_ image: CGImage, _ box: CGRect) -> Painted? {
        let found = isReady ? try? texts(image) : nil  // the picture alone helps as well
        let words = (found ?? []).compactMap { r in
            r.topCandidates(1).first.map { Painted.Word(text: $0.string, box: CGRect(x: box.minX + r.boundingBox.minX * box.width, y: box.minY + (1 - r.boundingBox.maxY) * box.height, width: r.boundingBox.width * box.width, height: r.boundingBox.height * box.height)) }
        }
        // One point of the screen is one point of the picture, as long as it is not too large to look at.
        let small = min(1, 1_400 / max(box.width, box.height)), size = CGSize(width: Int(box.width * small), height: Int(box.height * small))
        guard let page = CGContext(data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        page.interpolationQuality = .high; page.draw(image, in: CGRect(origin: .zero, size: size))
        guard let shown = page.makeImage(), let jpeg = NSBitmapImageRep(cgImage: shown).representation(using: .jpeg, properties: [.compressionFactor: 0.7]) else { return nil }
        return Painted(words: words, jpeg: jpeg, scale: small)
    }

    nonisolated(unsafe) private(set) static var isReady = false
    private static func texts(_ image: CGImage) throws -> [VNRecognizedTextObservation] {
        let ask = VNRecognizeTextRequest()
        ask.recognitionLevel = .accurate; ask.usesLanguageCorrection = false; ask.automaticallyDetectsLanguage = true
        try VNImageRequestHandler(cgImage: image).perform([ask])
        return ask.results ?? []
    }
    /// The first text of a program takes macOS up to 40 seconds, all others 0.06. So the first one is read before anybody needs it.
    static func warmUp() {
        guard Options.pictures else { return }
        DispatchQueue.global(qos: .utility).async {
            guard let page = CGContext(data: nil, width: 200, height: 60, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return }
            page.setFillColor(CGColor(gray: 1, alpha: 1)); page.fill(CGRect(x: 0, y: 0, width: 200, height: 60)); page.setFillColor(CGColor(gray: 0, alpha: 1))
            for x in [20, 60, 100] { page.fill(CGRect(x: x, y: 15, width: 8, height: 30)); page.fill(CGRect(x: x, y: 15, width: 24, height: 6)) }
            if let image = page.makeImage() { _ = try? texts(image) }
            isReady = true
        }
    }
}
