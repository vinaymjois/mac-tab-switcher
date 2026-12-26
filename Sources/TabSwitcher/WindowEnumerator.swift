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

    /// Returns user-facing windows in front-to-back order: windows on screen and minimized windows.
    /// Hidden windows and windows on other Spaces are excluded.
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

        // Keep windows that are on screen, or minimized windows the app reports through Accessibility.
        // Hidden helper windows fail both checks and are dropped.
        let onScreenIDs = Set(info.compactMap { entry -> CGWindowID? in
            (entry[kCGWindowIsOnscreen as String] as? Bool) == true ? entry[kCGWindowNumber as String] as? CGWindowID : nil
        })
        let axWindows = Dictionary(uniqueKeysWithValues: Set(items.map(\.pid)).map { ($0, accessibilityWindows(pid: $0)) })
        return items.filter { item in
            if onScreenIDs.contains(item.id) { return true }
            return axWindows[item.pid]?[item.id] == true
        }
    }

    /// Accessibility windows for the app, keyed by CGWindowID, with their minimized state.
    /// Empty when Accessibility is unavailable or the app reports no windows.
    private static func accessibilityWindows(pid: pid_t) -> [CGWindowID: Bool] {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(AXUIElementCreateApplication(pid), kAXWindowsAttribute as CFString, &value) == .success,
              let windows = value as? [AXUIElement] else { return [:] }

        var result: [CGWindowID: Bool] = [:]
        for window in windows {
            var windowID = CGWindowID(0)
            guard _AXUIElementGetWindow(window, &windowID) == .success, windowID != 0 else { continue }
            var minimized: CFTypeRef?
            AXUIElementCopyAttributeValue(window, kAXMinimizedAttribute as CFString, &minimized)
            result[windowID] = (minimized as? Bool) ?? false
        }
        return result
    }
}
