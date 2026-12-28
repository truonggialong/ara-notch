import AppKit
import ApplicationServices
import WindowsCore

/// Moves and resizes the front window of whatever app the user is working in, through the
/// Accessibility interface. macOS allows this only with Accessibility permission.
@MainActor
enum WindowMover {
    /// How long another app may take to answer one question, and to change its window. The system
    /// would wait six seconds, during which the notch does nothing when that app hangs.
    static let askTimeout: Float = 0.25
    private static let changeTimeout: Float = 1

    static var isTrusted: Bool {
        AXIsProcessTrusted()
    }

    enum Outcome: String {
        case done
        case noPermission
        /// The app in front has no window to move, or did not say where it is.
        case noWindow
        /// The app kept its window as it was.
        case refused
    }

    /// Snaps the front window to a zone of the display it is mostly on.
    /// - Parameter screen: the display to snap on; nil picks the one the window is mostly on.
    @discardableResult
    static func snap(to zone: SnapZone, on screen: NSScreen? = nil) -> Outcome {
        guard isTrusted else { return .noPermission }
        guard let window = frontWindow(), let current = frame(of: window),
              let primaryHeight = NSScreen.screens.first?.frame.height
        else { return .noWindow }

        let screens = NSScreen.screens
        let appKitFrame = SnapGeometry.frame(topLeft: current.origin, size: current.size, primaryScreenHeight: primaryHeight)
        guard let chosen = screen
            ?? SnapGeometry.displayIndex(for: appKitFrame, among: screens.map(\.frame)).map({ screens[$0] })
        else { return .noWindow }

        AXUIElementSetMessagingTimeout(window, changeTimeout)
        let target = zone.frame(in: chosen.visibleFrame)
        let origin = SnapGeometry.topLeftOrigin(of: target, primaryScreenHeight: primaryHeight)
        // Size first, then position, then size again: a window pressed against a display edge
        // may refuse to grow until it has been moved.
        let sized = setSize(target.size, of: window)
        let moved = setPosition(origin, of: window)
        // An app that answered neither is hanging: a third wait would only hold the notch up.
        guard sized || moved else { return .refused }
        _ = setSize(target.size, of: window)
        return sized && moved ? .done : .refused
    }

    /// Where the front window's top-left corner is, in the Accessibility interface's coordinates.
    static func frontWindowOrigin() -> CGPoint? {
        guard isTrusted, let window = frontWindow() else { return nil }
        return frame(of: window)?.origin
    }

    private static func frontWindow() -> AXUIElement? {
        guard let app = NSWorkspace.shared.frontmostApplication else { return nil }
        let element = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(element, askTimeout)
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXFocusedWindowAttribute as CFString, &value) == .success,
              let value, CFGetTypeID(value) == AXUIElementGetTypeID()
        else { return nil }
        let window = value as! AXUIElement
        // Each element has a timeout of its own.
        AXUIElementSetMessagingTimeout(window, askTimeout)
        return window
    }

    /// The window's frame with a top-left origin, as the Accessibility interface reports it.
    private static func frame(of window: AXUIElement) -> CGRect? {
        var positionValue: CFTypeRef?
        var sizeValue: CFTypeRef?
        guard AXUIElementCopyAttributeValue(window, kAXPositionAttribute as CFString, &positionValue) == .success,
              AXUIElementCopyAttributeValue(window, kAXSizeAttribute as CFString, &sizeValue) == .success,
              let positionValue, let sizeValue,
              CFGetTypeID(positionValue) == AXValueGetTypeID(), CFGetTypeID(sizeValue) == AXValueGetTypeID()
        else { return nil }
        var position = CGPoint.zero
        var size = CGSize.zero
        guard AXValueGetValue(positionValue as! AXValue, .cgPoint, &position),
              AXValueGetValue(sizeValue as! AXValue, .cgSize, &size)
        else { return nil }
        return CGRect(origin: position, size: size)
    }

    private static func setPosition(_ position: CGPoint, of window: AXUIElement) -> Bool {
        var position = position
        guard let value = AXValueCreate(.cgPoint, &position) else { return false }
        return AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, value) == .success
    }

    private static func setSize(_ size: CGSize, of window: AXUIElement) -> Bool {
        var size = size
        guard let value = AXValueCreate(.cgSize, &size) else { return false }
        return AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, value) == .success
    }
}
