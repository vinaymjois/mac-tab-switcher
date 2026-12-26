import AppKit

enum Thumbnailer {

    /// Captures the current contents of a window. Returns nil if capture is
    /// not permitted or the window has no drawable content.
    static func capture(windowID: CGWindowID) -> NSImage? {
        guard let cgImage = CGWindowListCreateImage(
            .null,
            .optionIncludingWindow,
            windowID,
            [.boundsIgnoreFraming, .bestResolution]
        ) else {
            return nil
        }
        return NSImage(cgImage: cgImage, size: .zero)
    }
}
