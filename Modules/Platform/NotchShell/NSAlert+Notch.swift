import AppKit

extension NSWindow.Level {
    /// The notch's own level: above the menu bar.
    static let notch = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue + 3)
}

extension NSAlert {
    /// Asks in front of the notch. An alert is an ordinary window, and the notch stays open above
    /// those when it is pinned or a note is being written: it covered the question.
    @MainActor
    public func runInFrontOfNotch() -> NSApplication.ModalResponse {
        raiseAboveNotch()
        NSApp.activate()
        return runModal()
    }

    /// Two above: the notch's own labels are one above it.
    @MainActor
    func raiseAboveNotch() {
        window.level = NSWindow.Level(rawValue: NSWindow.Level.notch.rawValue + 2)
    }
}
