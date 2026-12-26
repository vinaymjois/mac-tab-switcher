import AppKit
import Carbon.HIToolbox

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem?
    private let switcher = SwitcherController()

    func applicationDidFinishLaunching(_ notification: Notification) {
        setUpStatusItem()
        registerHotkeys()

        if !Permissions.accessibility {
            Permissions.requestAccessibility()
        }
        if !Permissions.screenRecording {
            Permissions.requestScreenRecording()
        }
    }

    private func registerHotkeys() {
        HotkeyCenter.shared.register(keyCode: kVK_Tab, modifiers: optionKey) { [weak self] in
            self?.switcher.show(forward: true)
        }
        HotkeyCenter.shared.register(keyCode: kVK_Tab, modifiers: optionKey | shiftKey) { [weak self] in
            self?.switcher.show(forward: false)
        }
    }

    private func setUpStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.image = NSImage(systemSymbolName: "rectangle.stack", accessibilityDescription: "Window Switcher")

        let menu = NSMenu()
        menu.addItem(withTitle: "Check Permissions…", action: #selector(checkPermissions), keyEquivalent: "")
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit Window Switcher", action: #selector(quit), keyEquivalent: "q")
        for menuItem in menu.items {
            menuItem.target = self
        }
        item.menu = menu
        statusItem = item
    }

    @objc private func checkPermissions() {
        let alert = NSAlert()
        alert.messageText = "Permissions"
        alert.informativeText = """
        Accessibility: \(Permissions.accessibility ? "granted" : "missing") (needed to bring windows to the front)
        Screen Recording: \(Permissions.screenRecording ? "granted" : "missing") (needed for thumbnails)
        """
        alert.addButton(withTitle: "Open Accessibility Settings")
        alert.addButton(withTitle: "OK")
        if alert.runModal() == .alertFirstButtonReturn {
            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
        }
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
