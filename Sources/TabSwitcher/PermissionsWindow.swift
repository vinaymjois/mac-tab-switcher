import AppKit
import SwiftUI

@MainActor
final class PermissionsModel: ObservableObject {
    @Published var accessibility = Permissions.accessibility
    @Published var screenRecording = Permissions.screenRecording

    func refresh() {
        accessibility = Permissions.accessibility
        screenRecording = Permissions.screenRecording
    }
}

/// Shows the permissions Tab Switcher needs and their live status.
@MainActor
final class PermissionsWindowController: NSObject, NSWindowDelegate {
    private let model = PermissionsModel()
    private var window: NSWindow?
    private var timer: Timer?

    var allGranted: Bool {
        Permissions.accessibility && Permissions.screenRecording
    }

    func show() {
        if window == nil {
            let win = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 460, height: 300),
                styleMask: [.titled, .closable],
                backing: .buffered,
                defer: false
            )
            win.title = "Tab Switcher Setup"
            win.isReleasedWhenClosed = false
            win.delegate = self
            win.contentView = NSHostingView(rootView: PermissionsView(model: model, onRestart: Self.restart))
            win.center()
            window = win
        }

        model.refresh()
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.model.refresh() }
        }

        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        timer?.invalidate()
        timer = nil
    }

    /// Relaunches after a short delay so the new instance doesn't race the old one for hotkeys.
    private static func restart() {
        let path = Bundle.main.bundlePath
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = ["-c", "sleep 1; /usr/bin/open \"$0\"", path]
        try? process.run()
        NSApp.terminate(nil)
    }
}

private struct PermissionsView: View {
    @ObservedObject var model: PermissionsModel
    let onRestart: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Tab Switcher needs two permissions")
                .font(.headline)

            PermissionRow(
                title: "Accessibility",
                detail: "Brings the window you pick to the front.",
                granted: model.accessibility
            ) {
                Permissions.requestAccessibility()
                open("Privacy_Accessibility")
            }

            PermissionRow(
                title: "Screen Recording",
                detail: "Shows window previews in the switcher.",
                granted: model.screenRecording
            ) {
                Permissions.requestScreenRecording()
                open("Privacy_ScreenCapture")
            }

            Divider()

            Text("After you turn on Screen Recording, restart Tab Switcher so macOS applies it.")
                .font(.callout)
                .foregroundStyle(.secondary)

            HStack {
                Spacer()
                Button("Restart Tab Switcher", action: onRestart)
            }
        }
        .padding(20)
        .frame(width: 460)
    }

    private func open(_ anchor: String) {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(anchor)") else { return }
        NSWorkspace.shared.open(url)
    }
}

private struct PermissionRow: View {
    let title: String
    let detail: String
    let granted: Bool
    let openSettings: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: granted ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .foregroundStyle(granted ? .green : .orange)
                .font(.title2)

            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body.weight(.semibold))
                Text(detail).font(.callout).foregroundStyle(.secondary)
                Text(granted ? "Granted" : "Missing").font(.caption)
                    .foregroundStyle(granted ? .green : .orange)
            }

            Spacer()

            if !granted {
                Button("Open Settings", action: openSettings)
            }
        }
    }
}
