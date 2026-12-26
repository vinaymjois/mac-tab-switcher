import AppKit
import ScreenCaptureKit

enum Thumbnailer {

    /// Captures every window concurrently and reports each thumbnail as soon as it is ready.
    /// Returns nothing for windows that cannot be captured.
    static func captureAll(
        windowIDs: [CGWindowID],
        onEach: @escaping @MainActor (CGWindowID, NSImage) -> Void
    ) async {
        if #available(macOS 14.0, *) {
            await captureWithScreenCaptureKit(windowIDs: windowIDs, onEach: onEach)
        } else {
            for id in windowIDs {
                guard let cgImage = legacyCapture(windowID: id) else { continue }
                await onEach(id, NSImage(cgImage: cgImage, size: .zero))
            }
        }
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

    /// Fetches the shareable window list once, then captures the requested windows in parallel.
    @available(macOS 14.0, *)
    private static func captureWithScreenCaptureKit(
        windowIDs: [CGWindowID],
        onEach: @escaping @MainActor (CGWindowID, NSImage) -> Void
    ) async {
        guard let content = try? await SCShareableContent.excludingDesktopWindows(
            false, onScreenWindowsOnly: false
        ) else {
            return
        }
        let scale = await MainActor.run { NSScreen.main?.backingScaleFactor ?? 2 }
        let windows = windowIDs.compactMap { id in content.windows.first { $0.windowID == id } }

        await withTaskGroup(of: (CGWindowID, NSImage?).self) { group in
            for window in windows {
                group.addTask {
                    let filter = SCContentFilter(desktopIndependentWindow: window)
                    let config = SCStreamConfiguration()
                    config.width = max(1, Int(window.frame.width * scale))
                    config.height = max(1, Int(window.frame.height * scale))
                    config.showsCursor = false
                    guard let image = try? await SCScreenshotManager.captureImage(
                        contentFilter: filter, configuration: config
                    ) else {
                        return (window.windowID, nil)
                    }
                    return (window.windowID, NSImage(cgImage: image, size: .zero))
                }
            }
            for await (id, image) in group {
                if let image {
                    await onEach(id, image)
                }
            }
        }
    }
}

