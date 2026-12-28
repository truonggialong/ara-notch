import AppKit
import ApplicationServices
import NotchShell

/// Sends ⌘V to the app the user is working in. macOS only allows this with Accessibility permission.
@MainActor
enum Paster {
    /// The V key of the keyboard layout in use.
    static var vKeyCode: CGKeyCode { KeyboardLayout.keyCode(for: "v", else: 9) }

    static var isTrusted: Bool {
        AXIsProcessTrusted()
    }

    static func openAccessibilitySettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")
        else { return }
        NSWorkspace.shared.open(url)
    }

    static func pasteIntoFrontmostApp() {
        guard isTrusted else { return }
        let source = CGEventSource(stateID: .combinedSessionState)
        let vKeyCode = vKeyCode
        for isDown in [true, false] {
            let event = CGEvent(keyboardEventSource: source, virtualKey: vKeyCode, keyDown: isDown)
            event?.flags = .maskCommand
            // Marked as this app's own, so the copy stack does not count it as a paste by the user.
            event?.setIntegerValueField(.eventSourceUserData, value: PasteKeyTap.ownEventMarker)
            event?.post(tap: .cghidEventTap)
        }
    }
}
