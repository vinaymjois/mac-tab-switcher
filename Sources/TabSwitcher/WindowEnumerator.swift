import AppKit

struct WindowItem: Identifiable {
    let id: CGWindowID
    let pid: pid_t
    let appName: String
    let title: String
    let icon: NSImage

    var displayTitle: String {
        title.isEmpty ? appName : title
    }
}

enum WindowEnumerator {

    /// Returns user-facing windows in front-to-back order: windows on screen, minimized windows,
    /// and windows on other Spaces. Hidden helper windows are excluded.
    static func switchableWindows() -> [WindowItem] {
        let options: CGWindowListOption = [.optionAll, .excludeDesktopElements]
        guard let info = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] else {
            return []
        }

        let ownPID = ProcessInfo.processInfo.processIdentifier

        let items = info.compactMap { entry -> WindowItem? in
            guard let id = entry[kCGWindowNumber as String] as? CGWindowID,
                  let pid = entry[kCGWindowOwnerPID as String] as? pid_t,
                  pid != ownPID,
                  (entry[kCGWindowLayer as String] as? Int) == 0,
                  (entry[kCGWindowAlpha as String] as? Double ?? 1) > 0,
                  let boundsDict = entry[kCGWindowBounds as String] as? [String: Any],
                  let bounds = CGRect(dictionaryRepresentation: boundsDict as CFDictionary),
                  bounds.width >= 100, bounds.height >= 80,
                  let app = NSRunningApplication(processIdentifier: pid),
                  app.activationPolicy == .regular
            else { return nil }

            let appName = app.localizedName ?? (entry[kCGWindowOwnerName as String] as? String ?? "Unknown")
            let title = entry[kCGWindowName as String] as? String ?? ""
            let icon = app.icon ?? NSImage(systemSymbolName: "app", accessibilityDescription: nil) ?? NSImage()

            return WindowItem(id: id, pid: pid, appName: appName, title: title, icon: icon)
        }

        // Off-screen windows are minimized or on another Space. Accessibility doesn't report windows
        // on other Spaces for every app, so they are kept by title instead. Untitled off-screen
        // windows are hidden helper windows.
        let onScreenIDs = Set(info.compactMap { entry -> CGWindowID? in
            (entry[kCGWindowIsOnscreen as String] as? Bool) == true ? entry[kCGWindowNumber as String] as? CGWindowID : nil
        })
        return items.filter { item in
            onScreenIDs.contains(item.id) || !item.title.isEmpty
        }
    }
}

/// Bridges CGWindowIDs and Accessibility windows, which the public API does not connect.
enum AccessibilityWindows {

    /// Windows of an app, keyed by CGWindowID. Empty when Accessibility is unavailable.
    static func windows(pid: pid_t) -> [(id: CGWindowID, element: AXUIElement)] {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(AXUIElementCreateApplication(pid), kAXWindowsAttribute as CFString, &value) == .success,
              let elements = value as? [AXUIElement] else { return [] }

        return elements.compactMap { element in
            var windowID = CGWindowID(0)
            guard _AXUIElementGetWindow(element, &windowID) == .success, windowID != 0 else { return nil }
            return (windowID, element)
        }
    }
}
