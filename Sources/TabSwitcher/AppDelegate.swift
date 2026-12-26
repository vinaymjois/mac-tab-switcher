import AppKit
import Carbon.HIToolbox

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem?
    private let switcher = SwitcherController()
    private let permissions = PermissionsWindowController()

    func applicationDidFinishLaunching(_ notification: Notification) {
        setUpStatusItem()
        registerHotkeys()

        if !permissions.allGranted {
            permissions.show()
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
        item.button?.image = NSImage(systemSymbolName: "rectangle.stack", accessibilityDescription: "Tab Switcher")

        let menu = NSMenu()
        menu.addItem(withTitle: "Permissions…", action: #selector(showPermissions), keyEquivalent: "")
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit Tab Switcher", action: #selector(quit), keyEquivalent: "q")
        for menuItem in menu.items {
            menuItem.target = self
        }
        item.menu = menu
        statusItem = item
    }

    @objc private func showPermissions() {
        permissions.show()
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
