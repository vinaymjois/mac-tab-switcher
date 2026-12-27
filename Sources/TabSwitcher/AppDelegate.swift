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

        let styleMenu = NSMenu()
        for style in SwitcherStyle.allCases {
            let styleItem = NSMenuItem(title: style.menuTitle, action: #selector(selectStyle(_:)), keyEquivalent: "")
            styleItem.representedObject = style.rawValue
            styleItem.state = style == SwitcherStyle.saved ? .on : .off
            styleMenu.addItem(styleItem)
        }
        let styleParent = NSMenuItem(title: "Switcher Style", action: nil, keyEquivalent: "")
        styleParent.submenu = styleMenu
        menu.addItem(styleParent)

        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit Tab Switcher", action: #selector(quit), keyEquivalent: "q")
        for menuItem in menu.items {
            menuItem.target = self
        }
        for styleItem in styleMenu.items {
            styleItem.target = self
        }
        item.menu = menu
        statusItem = item
    }

    @objc private func selectStyle(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let style = SwitcherStyle(rawValue: raw) else { return }
        SwitcherStyle.saved = style
        sender.menu?.items.forEach { $0.state = $0 === sender ? .on : .off }
    }

    @objc private func showPermissions() {
        permissions.show()
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
