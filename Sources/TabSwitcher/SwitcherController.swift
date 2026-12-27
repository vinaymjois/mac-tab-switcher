import AppKit
import Carbon.HIToolbox
import SwiftUI

/// Drives the Option+Tab switcher: opens the panel, cycles selection, and commits when Option is released.
@MainActor
final class SwitcherController {
    private let model = SwitcherModel()
    private var panel: SwitcherPanel?
    private var pollTimer: Timer?
    private var escapeHotkeys: [UInt32] = []
    private var thumbnailTask: Task<Void, Never>?
    /// The app that was frontmost before the switcher took focus, restored if nothing is raised.
    private var previousApp: NSRunningApplication?

    var isVisible: Bool { panel?.isVisible ?? false }

    /// Opens the switcher, or advances the selection if it is already open.
    func show(forward: Bool) {
        if isVisible {
            move(forward: forward)
            return
        }

        let items = WindowEnumerator.switchableWindows()
        guard !items.isEmpty else { return }

        previousApp = NSWorkspace.shared.frontmostApplication
        model.items = items
        model.query = ""
        model.style = SwitcherStyle.saved
        model.thumbnails = [:]
        // Forward starts on the previous window, matching the familiar Alt-Tab behavior. Backward starts on the last window.
        model.selectedIndex = forward ? (items.count > 1 ? 1 : 0) : items.count - 1
        model.generation += 1

        let panel = makePanelIfNeeded()
        resize(panel)
        center(panel)
        panel.makeKeyAndOrderFront(nil)
        // Typed keys reach the panel only while this app is active.
        NSApp.activate(ignoringOtherApps: true)

        // Option is still held while the switcher is open, so Escape is registered with Option (and Shift+Option).
        escapeHotkeys = [optionKey, optionKey | shiftKey].compactMap { modifiers in
            HotkeyCenter.shared.register(keyCode: kVK_Escape, modifiers: modifiers) { [weak self] in
                self?.cancel()
            }
        }
        startPollingOptionKey()
        if model.style == .cards {
            loadThumbnails(for: items, generation: model.generation)
        }
    }

    func move(forward: Bool) {
        model.selectedIndex = SwitcherModel.nextIndex(from: model.selectedIndex, count: model.visibleItems.count, forward: forward)
    }

    /// Raises the selected window and closes the switcher. With nothing selected, the previous app is restored.
    func commit() {
        guard isVisible else { return }
        let visible = model.visibleItems
        let selected = visible.indices.contains(model.selectedIndex) ? visible[model.selectedIndex] : nil
        close()
        if let selected {
            WindowRaiser.raise(selected)
        } else {
            previousApp?.activate(options: [])
        }
    }

    func cancel() {
        guard isVisible else { return }
        close()
        previousApp?.activate(options: [])
    }

    /// Keys typed while the switcher is open. Return raises the selection, Delete edits the search, arrows move,
    /// digits 1–9 jump to that card, and other printable characters add to the search.
    private func handleKey(_ event: NSEvent) {
        switch Int(event.keyCode) {
        case kVK_Return, kVK_ANSI_KeypadEnter:
            commit()
            return
        case kVK_Delete:
            if !model.query.isEmpty {
                updateQuery(String(model.query.dropLast()))
            }
            return
        case kVK_LeftArrow:
            move(forward: false)
            return
        case kVK_RightArrow:
            move(forward: true)
            return
        default:
            break
        }

        guard !event.modifierFlags.contains(.command),
              let typed = event.charactersIgnoringModifiers, typed.count == 1,
              let scalar = typed.unicodeScalars.first, scalar.value >= 0x20, scalar.value != 0x7F else { return }

        if typed.first?.isNumber == true {
            if let index = SwitcherModel.index(forNumberKey: typed, count: model.visibleItems.count) {
                model.selectedIndex = index
            }
        } else {
            updateQuery(model.query + typed)
        }
    }

    /// Filters the cards and starts again from the first match.
    private func updateQuery(_ query: String) {
        model.query = query
        model.selectedIndex = 0
        model.generation += 1
        if let panel { resize(panel) }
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
            self.model.selectedIndex = min(self.model.selectedIndex, max(self.model.visibleItems.count - 1, 0))
            self.resize(panel)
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

    private func makePanelIfNeeded() -> SwitcherPanel {
        if let panel { return panel }

        let panel = SwitcherPanel(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.onKeyDown = { [weak self] event in
            self?.handleKey(event)
        }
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

    /// Sizes the panel for the filtered windows: a horizontal strip of cards, or a vertical list of rows.
    private func resize(_ panel: SwitcherPanel) {
        let count = model.visibleItems.count
        let screen = (NSScreen.main ?? NSScreen.screens.first)?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1200, height: 800)
        let size: NSSize
        switch model.style {
        case .cards:
            let visibleCount = max(min(count, 8), 1)
            let width = min(CGFloat(visibleCount) * (SwitcherView.cardWidth + 12) + 40, screen.width - 40)
            size = NSSize(width: width, height: SwitcherView.cardHeight + 40 + SwitcherView.searchBarHeight)
        case .list:
            let visibleRows = max(min(count, 10), 1)
            size = NSSize(width: SwitcherView.listWidth, height: CGFloat(visibleRows) * SwitcherView.rowHeight + 40 + SwitcherView.searchBarHeight)
        }
        panel.setContentSize(size)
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
    /// Index into `visibleItems`, not `items`.
    @Published var selectedIndex: Int = 0
    @Published var thumbnails: [CGWindowID: NSImage] = [:]
    @Published var generation: Int = 0
    @Published var query: String = ""
    @Published var style: SwitcherStyle = .cards

    /// Windows whose app name or title contains the search text, in the same order as `items`.
    var visibleItems: [WindowItem] {
        guard !query.isEmpty else { return items }
        return items.filter { item in
            item.appName.localizedCaseInsensitiveContains(query) || item.title.localizedCaseInsensitiveContains(query)
        }
    }

    /// Index after one step, wrapping at both ends. Returns 0 when there is nothing to select.
    static func nextIndex(from current: Int, count: Int, forward: Bool) -> Int {
        guard count > 0 else { return 0 }
        return (current + (forward ? 1 : -1) + count) % count
    }

    /// Maps a digit key 1–9 to a card index. Returns nil for other keys or when there is no card at that position.
    static func index(forNumberKey key: String, count: Int) -> Int? {
        guard let digit = Int(key), (1...9).contains(digit), digit <= count else { return nil }
        return digit - 1
    }
}
