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

    /// Returns user-facing windows in front-to-back order, including windows
    /// on other Spaces and minimized windows.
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

        // Hidden helper windows (for example Electron's) pass the checks above but are
        // not exposed through Accessibility, so keep only windows the app reports as real.
        let axIDs = Dictionary(uniqueKeysWithValues: Set(items.map(\.pid)).map { ($0, accessibilityWindowIDs(pid: $0)) })
        return items.filter { item in
            let ids = axIDs[item.pid] ?? []
            return ids.isEmpty || ids.contains(item.id)
        }
    }

    /// Window IDs the app exposes through Accessibility, including minimized windows.
    /// Returns an empty set when Accessibility is unavailable or reports nothing, so the caller keeps all windows.
    private static func accessibilityWindowIDs(pid: pid_t) -> Set<CGWindowID> {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(AXUIElementCreateApplication(pid), kAXWindowsAttribute as CFString, &value) == .success,
              let windows = value as? [AXUIElement] else { return [] }

        var ids = Set<CGWindowID>()
        for window in windows {
            var windowID = CGWindowID(0)
            if _AXUIElementGetWindow(window, &windowID) == .success, windowID != 0 {
                ids.insert(windowID)
            }
        }
        return ids
    }
}
