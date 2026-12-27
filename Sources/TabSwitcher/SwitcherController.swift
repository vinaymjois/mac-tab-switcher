import AppKit
import Carbon.HIToolbox
import SwiftUI

/// Drives the Option+Tab switcher: opens the panel, cycles selection, and commits when Option is released.
@MainActor
final class SwitcherController {
    private let model = SwitcherModel()
    private var panel: NSPanel?
    private var pollTimer: Timer?
    private var escapeHotkeys: [UInt32] = []
    private var thumbnailTask: Task<Void, Never>?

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
        // Forward starts on the previous window, matching the familiar Alt-Tab behavior. Backward starts on the last window.
        model.selectedIndex = forward ? (items.count > 1 ? 1 : 0) : items.count - 1
        model.generation += 1

        let panel = makePanelIfNeeded()
        resize(panel, itemCount: items.count)
        center(panel)
        panel.orderFrontRegardless()

        // Option is still held while the switcher is open, so Escape is registered with Option (and Shift+Option).
        escapeHotkeys = [optionKey, optionKey | shiftKey].compactMap { modifiers in
            HotkeyCenter.shared.register(keyCode: kVK_Escape, modifiers: modifiers) { [weak self] in
                self?.cancel()
            }
        }
        startPollingOptionKey()
        loadThumbnails(for: items, generation: model.generation)
    }

    func move(forward: Bool) {
        model.selectedIndex = SwitcherModel.nextIndex(from: model.selectedIndex, count: model.items.count, forward: forward)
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

    /// Closes one window. Quits the app only when this is its last window in the switcher.
    private func close(_ item: WindowItem) {
        let hasOtherWindows = model.items.contains { $0.pid == item.pid && $0.id != item.id }
        if hasOtherWindows {
            WindowRaiser.closeWindow(item)
        } else {
            NSRunningApplication(processIdentifier: item.pid)?.terminate()
        }

        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 700_000_000)
            guard let self, self.isVisible, let panel = self.panel else { return }
            let items = WindowEnumerator.switchableWindows()
            guard !items.isEmpty else {
                self.cancel()
                return
            }
            self.model.items = items
            self.model.selectedIndex = min(self.model.selectedIndex, items.count - 1)
            self.resize(panel, itemCount: items.count)
            self.center(panel)
        }
    }

    private func close() {
        pollTimer?.invalidate()
        pollTimer = nil
        thumbnailTask?.cancel()
        thumbnailTask = nil
        escapeHotkeys.forEach { HotkeyCenter.shared.unregister($0) }
        escapeHotkeys = []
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

    /// Thumbnails are captured in one batch so the window list is fetched once and captures run in parallel.
    /// Each thumbnail appears as soon as it is ready, and stale results from a previous open are discarded.
    private func loadThumbnails(for items: [WindowItem], generation: Int) {
        thumbnailTask?.cancel()
        thumbnailTask = Task { [weak self] in
            await Thumbnailer.captureAll(windowIDs: items.map(\.id)) { id, image in
                guard let self, self.model.generation == generation else { return }
                self.model.thumbnails[id] = image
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

        let view = SwitcherView(
            model: model,
            onSelect: { [weak self] index in
                self?.model.selectedIndex = index
                self?.commit()
            },
            onClose: { [weak self] item in
                self?.close(item)
            }
        )
        let hosting = NSHostingView(rootView: view)
        panel.contentView = hosting
        self.panel = panel
        return panel
    }

    private func resize(_ panel: NSPanel, itemCount: Int) {
        let visibleCount = min(itemCount, 8)
        let width = min(CGFloat(visibleCount) * (SwitcherView.cardWidth + 12) + 40, (NSScreen.main?.visibleFrame.width ?? 1200) - 40)
        panel.setContentSize(NSSize(width: width, height: SwitcherView.cardHeight + 40))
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
    @Published var generation: Int = 0

    /// Index after one step, wrapping at both ends. Returns 0 when there is nothing to select.
    static func nextIndex(from current: Int, count: Int, forward: Bool) -> Int {
        guard count > 0 else { return 0 }
        return (current + (forward ? 1 : -1) + count) % count
    }
}
