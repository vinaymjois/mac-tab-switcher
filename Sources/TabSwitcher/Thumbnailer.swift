import AppKit
import ScreenCaptureKit

enum Thumbnailer {

    /// Captures the current contents of a window. Returns nil if capture is
    /// not permitted or the window has no drawable content.
    static func capture(windowID: CGWindowID) async -> NSImage? {
        let cgImage: CGImage?
        if #available(macOS 14.0, *) {
            cgImage = await captureWithScreenCaptureKit(windowID: windowID)
        } else {
            cgImage = legacyCapture(windowID: windowID)
        }
        guard let cgImage else { return nil }
        return NSImage(cgImage: cgImage, size: .zero)
    }

    /// `CGWindowListCreateImage` is marked unavailable in recent SDKs and returns nil on
    /// newer systems, so it is resolved at runtime for the macOS 12.3–13 fallback only.
    private typealias LegacyCreateImage = @convention(c) (
        CGRect, CGWindowListOption, CGWindowID, CGWindowImageOption
    ) -> Unmanaged<CGImage>?

    private static func legacyCapture(windowID: CGWindowID) -> CGImage? {
        guard let symbol = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGWindowListCreateImage") else {
            return nil
        }
        let create = unsafeBitCast(symbol, to: LegacyCreateImage.self)
        return create(.null, .optionIncludingWindow, windowID, [.boundsIgnoreFraming, .bestResolution])?
            .takeRetainedValue()
    }

    @available(macOS 14.0, *)
    private static func captureWithScreenCaptureKit(windowID: CGWindowID) async -> CGImage? {
        do {
            let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false)
            guard let window = content.windows.first(where: { $0.windowID == windowID }) else {
                return nil
            }
            let scale = await MainActor.run { NSScreen.main?.backingScaleFactor ?? 2 }
            let filter = SCContentFilter(desktopIndependentWindow: window)
            let config = SCStreamConfiguration()
            config.width = max(1, Int(window.frame.width * scale))
            config.height = max(1, Int(window.frame.height * scale))
            config.showsCursor = false
            return try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
        } catch {
            return nil
        }
    }
}
