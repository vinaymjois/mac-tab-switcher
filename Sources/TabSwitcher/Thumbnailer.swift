import AppKit
import ScreenCaptureKit

enum Thumbnailer {

    /// Pixel size to capture a window at so it fits the preview area with its aspect ratio kept.
    /// Windows already smaller than the preview are captured at native size, never upscaled.
    static func captureSize(for windowSize: CGSize, fitting previewSize: CGSize, scale: CGFloat) -> CGSize {
        guard windowSize.width > 0, windowSize.height > 0 else { return CGSize(width: 1, height: 1) }
        let fit = min(1, previewSize.width / windowSize.width, previewSize.height / windowSize.height)
        return CGSize(
            width: max(1, (windowSize.width * scale * fit).rounded()),
            height: max(1, (windowSize.height * scale * fit).rounded())
        )
    }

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
                guard !Task.isCancelled else { return }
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
        let (scale, previewSize) = await MainActor.run {
            (NSScreen.main?.backingScaleFactor ?? 2, SwitcherView.previewSize)
        }
        let windows = windowIDs.compactMap { id in content.windows.first { $0.windowID == id } }
        guard !Task.isCancelled else { return }

        await withTaskGroup(of: (CGWindowID, NSImage?).self) { group in
            for window in windows {
                group.addTask {
                    guard !Task.isCancelled else { return (window.windowID, nil) }
                    let filter = SCContentFilter(desktopIndependentWindow: window)
                    let config = SCStreamConfiguration()
                    let size = captureSize(for: window.frame.size, fitting: previewSize, scale: scale)
                    config.width = Int(size.width)
                    config.height = Int(size.height)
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
                guard !Task.isCancelled else {
                    group.cancelAll()
                    return
                }
                if let image {
                    await onEach(id, image)
                }
            }
        }
    }
}

