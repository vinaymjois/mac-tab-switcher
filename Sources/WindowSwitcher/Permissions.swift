import AppKit
import ApplicationServices

enum Permissions {

    static var screenRecording: Bool {
        CGPreflightScreenCaptureAccess()
    }

    static var accessibility: Bool {
        AXIsProcessTrusted()
    }

    static func requestScreenRecording() {
        _ = CGRequestScreenCaptureAccess()
    }

    static func requestAccessibility() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }
}
