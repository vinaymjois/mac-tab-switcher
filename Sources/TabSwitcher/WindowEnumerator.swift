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

        // Off-screen windows are either minimized or on another Space. Both are kept when Accessibility
        // reports them as a real window of the app; hidden helper windows are not reported that way.
        // Accessibility is queried only when an off-screen window needs checking.
        let onScreenIDs = Set(info.compactMap { entry -> CGWindowID? in
            (entry[kCGWindowIsOnscreen as String] as? Bool) == true ? entry[kCGWindowNumber as String] as? CGWindowID : nil
        })
        var accessibilityIDs: [pid_t: Set<CGWindowID>] = [:]
        return items.filter { item in
            if onScreenIDs.contains(item.id) { return true }
            if accessibilityIDs[item.pid] == nil {
                accessibilityIDs[item.pid] = AccessibilityWindows.windowIDs(pid: item.pid)
            }
            return accessibilityIDs[item.pid]?.contains(item.id) == true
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

    static func windowIDs(pid: pid_t) -> Set<CGWindowID> {
        Set(windows(pid: pid).map(\.id))
    }
}
