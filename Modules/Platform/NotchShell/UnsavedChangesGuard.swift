import AppKit

/// Asks before a window with unsaved work closes. Set as the window's delegate and kept alive by
/// whoever keeps the window. Only the close button, ⌘W and `performClose` ask; `close()` does not,
/// so saving can close the window without a question.
@MainActor
public final class UnsavedChangesGuard: NSObject, NSWindowDelegate {
    public enum Answer {
        case save, discard, cancel
    }

    private let hasChanges: () -> Bool
    /// Saves, and closes the window itself once saved.
    private let save: () -> Void
    private let ask: () -> Answer

    public init(
        hasChanges: @escaping () -> Bool, save: @escaping () -> Void,
        ask: @escaping () -> Answer = { UnsavedChangesGuard.askUser() }
    ) {
        self.hasChanges = hasChanges
        self.save = save
        self.ask = ask
    }

    public func windowShouldClose(_ sender: NSWindow) -> Bool {
        guard hasChanges() else { return true }
        // The question is about the window the user sees.
        if sender.isMiniaturized { sender.deminiaturize(nil) }
        if sender.isVisible { sender.makeKeyAndOrderFront(nil) }
        switch ask() {
        case .discard:
            return true
        case .save:
            save()
            return false
        case .cancel:
            return false
        }
    }

    public static func askUser() -> Answer {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = L10n.string("unsaved.title")
        alert.informativeText = L10n.string("unsaved.detail")
        alert.addButton(withTitle: L10n.string("unsaved.save"))
        alert.addButton(withTitle: L10n.string("settings.cancel")).keyEquivalent = "\u{1b}"
        alert.addButton(withTitle: L10n.string("unsaved.discard")).hasDestructiveAction = true
        return switch alert.runInFrontOfNotch() {
        case .alertFirstButtonReturn: .save
        case .alertThirdButtonReturn: .discard
        default: .cancel
        }
    }

    /// For quitting: goes through the open windows and asks about each with unsaved work. False as
    /// soon as one is to stay open.
    public static func closeAll(_ windows: [NSWindow]) -> Bool {
        for window in windows {
            guard window.delegate?.windowShouldClose?(window) ?? true else {
                // Saved windows close themselves; one still up was cancelled, or not saved.
                if window.isVisible || window.isMiniaturized { return false }
                continue
            }
            window.close()
        }
        return true
    }
}
