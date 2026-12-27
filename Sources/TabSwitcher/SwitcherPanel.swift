import AppKit

/// Non-activating panel that can still become key, so it receives typed characters for search and number keys.
final class SwitcherPanel: NSPanel {
    var onKeyDown: ((NSEvent) -> Void)?

    override var canBecomeKey: Bool { true }

    override func keyDown(with event: NSEvent) {
        onKeyDown?(event)
    }
}
