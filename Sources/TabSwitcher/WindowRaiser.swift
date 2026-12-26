import AppKit

/// Private but long-standing HIServices symbol that maps an AX window to its CGWindowID.
/// Needed because the public Accessibility API has no way to match a CGWindowID to an AXUIElement.
@_silgen_name("_AXUIElementGetWindow")
func _AXUIElementGetWindow(_ element: AXUIElement, _ windowID: UnsafeMutablePointer<CGWindowID>) -> AXError

enum WindowRaiser {

    /// Activates the owning app, unminimizes the window if needed, and raises it.
    /// Requires Accessibility permission; without it this is a silent no-op.
    static func raise(_ item: WindowItem) {
        guard let app = NSRunningApplication(processIdentifier: item.pid) else { return }
        app.activate(options: [.activateAllWindows])

        guard let window = AccessibilityWindows.windows(pid: item.pid).first(where: { $0.id == item.id })?.element else {
            return
        }
        AXUIElementSetAttributeValue(window, kAXMinimizedAttribute as CFString, kCFBooleanFalse)
        AXUIElementPerformAction(window, kAXRaiseAction as CFString)
        AXUIElementSetAttributeValue(window, kAXMainAttribute as CFString, kCFBooleanTrue)
    }

    /// Presses the window's close button, so only this window closes and the app keeps its other windows.
    static func closeWindow(_ item: WindowItem) {
        guard let window = AccessibilityWindows.windows(pid: item.pid).first(where: { $0.id == item.id })?.element else {
            return
        }
        var button: CFTypeRef?
        guard AXUIElementCopyAttributeValue(window, kAXCloseButtonAttribute as CFString, &button) == .success,
              let button else { return }
        AXUIElementPerformAction(button as! AXUIElement, kAXPressAction as CFString)
    }
}
