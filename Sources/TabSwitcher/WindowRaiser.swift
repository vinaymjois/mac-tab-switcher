import AppKit

/// Private but long-standing HIServices symbol that maps an AX window to its CGWindowID.
/// Needed because the public Accessibility API has no way to match a CGWindowID to an AXUIElement.
@_silgen_name("_AXUIElementGetWindow")
private func _AXUIElementGetWindow(_ element: AXUIElement, _ windowID: UnsafeMutablePointer<CGWindowID>) -> AXError

enum WindowRaiser {

    /// Activates the owning app, unminimizes the window if needed, and raises it.
    /// Requires Accessibility permission; without it this is a silent no-op.
    static func raise(_ item: WindowItem) {
        guard let app = NSRunningApplication(processIdentifier: item.pid) else { return }
        app.activate(options: [.activateAllWindows])

        let axApp = AXUIElementCreateApplication(item.pid)
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(axApp, kAXWindowsAttribute as CFString, &value) == .success,
              let windows = value as? [AXUIElement] else { return }

        for window in windows {
            var windowID = CGWindowID(0)
            guard _AXUIElementGetWindow(window, &windowID) == .success, windowID == item.id else { continue }

            AXUIElementSetAttributeValue(window, kAXMinimizedAttribute as CFString, kCFBooleanFalse)
            AXUIElementPerformAction(window, kAXRaiseAction as CFString)
            AXUIElementSetAttributeValue(window, kAXMainAttribute as CFString, kCFBooleanTrue)
            return
        }
    }
}
