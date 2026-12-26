import AppKit
import Carbon.HIToolbox
import SwiftUI

/// Drives the Option+Tab switcher: opens the panel, cycles selection, and commits when Option is released.
@MainActor
final class SwitcherController {
    private let model = SwitcherModel()
    private var panel: NSPanel?
    private var pollTimer: Timer?
    private var escapeHotkey: UInt32?
    private var loadGeneration = 0

    private let cardWidth: CGFloat = 220
    private let cardHeight: CGFloat = 170

    var isVisible: Bool { panel?.isVisible ?? false }

    /// Opens the switcher, or advances the selection if it is already open.
    func show(forward: Bool) {
        if isVisible {
            move(forward: forward)
            return
        }

        let items = WindowEnumerator.switchableWindows()
        guard !items.isEmpty else { return }

        model.items = items
        model.thumbnails = [:]
        // Start on the previous window, matching the familiar Alt-Tab behavior.
        model.selectedIndex = items.count > 1 ? 1 : 0
        model.generation += 1

        let panel = makePanelIfNeeded()
        resize(panel, itemCount: items.count)
        center(panel)
        panel.orderFrontRegardless()

        escapeHotkey = HotkeyCenter.shared.register(keyCode: kVK_Escape, modifiers: 0) { [weak self] in
            self?.cancel()
        }
        startPollingOptionKey()
        loadThumbnails(for: items, generation: model.generation)
    }

    func move(forward: Bool) {
        let count = model.items.count
        guard count > 0 else { return }
        model.selectedIndex = (model.selectedIndex + (forward ? 1 : -1) + count) % count
    }

    /// Raises the selected window and closes the switcher.
    func commit() {
        guard isVisible else { return }
        let selected = model.items.indices.contains(model.selectedIndex) ? model.items[model.selectedIndex] : nil
        close()
        if let selected {
            WindowRaiser.raise(selected)
        }
    }

    func cancel() {
        guard isVisible else { return }
        close()
    }

    private func close() {
        pollTimer?.invalidate()
        pollTimer = nil
        if let escapeHotkey {
            HotkeyCenter.shared.unregister(escapeHotkey)
            self.escapeHotkey = nil
        }
        loadGeneration += 1
        panel?.orderOut(nil)
    }

    /// Carbon hotkeys report presses only, so the release of Option is detected by polling modifier state.
    private func startPollingOptionKey() {
        pollTimer?.invalidate()
        let timer = Timer(timeInterval: 0.03, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.isVisible else { return }
                let optionHeld = CGEventSource.flagsState(.combinedSessionState).contains(.maskAlternate)
                if !optionHeld {
                    self.commit()
                }
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        pollTimer = timer
    }

    /// Thumbnails are captured off the main thread so that a slow window does not stall the panel.
    private func loadThumbnails(for items: [WindowItem], generation: Int) {
        Task.detached(priority: .userInitiated) {
            for item in items {
                let image = Thumbnailer.capture(windowID: item.id)
                await MainActor.run { [weak self] in
                    guard let self, self.model.generation == generation else { return }
                    if let image {
                        self.model.thumbnails[item.id] = image
                    }
                }
            }
        }
    }

    private func makePanelIfNeeded() -> NSPanel {
        if let panel { return panel }

        let panel = NSPanel(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .popUpMenu
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        panel.hidesOnDeactivate = false

        let view = SwitcherView(model: model, cardWidth: cardWidth, cardHeight: cardHeight) { [weak self] index in
            self?.model.selectedIndex = index
            self?.commit()
        }
        let hosting = NSHostingView(rootView: view)
        panel.contentView = hosting
        self.panel = panel
        return panel
    }

    private func resize(_ panel: NSPanel, itemCount: Int) {
        let visibleCount = min(itemCount, 8)
        let width = min(CGFloat(visibleCount) * (cardWidth + 12) + 40, (NSScreen.main?.visibleFrame.width ?? 1200) - 40)
        panel.setContentSize(NSSize(width: width, height: cardHeight + 40))
    }

    private func center(_ panel: NSPanel) {
        let screen = NSScreen.main ?? NSScreen.screens.first
        guard let frame = screen?.visibleFrame else { return }
        let size = panel.frame.size
        let origin = NSPoint(x: frame.midX - size.width / 2, y: frame.midY - size.height / 2)
        panel.setFrameOrigin(origin)
    }
}

@MainActor
final class SwitcherModel: ObservableObject {
    @Published var items: [WindowItem] = []
    @Published var selectedIndex: Int = 0
    @Published var thumbnails: [CGWindowID: NSImage] = [:]
    var generation: Int = 0
}
