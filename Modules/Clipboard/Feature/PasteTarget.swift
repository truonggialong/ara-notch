import AppKit

/// The app the user was working in before a window of this app came to the front. A paste asked
/// for in the Library goes there: with the Library in front, ⌘V landed in its own search field.
@MainActor
final class PasteTarget {
    private(set) var app: NSRunningApplication?
    private var observer: (center: NotificationCenter, token: NSObjectProtocol)?

    func start(
        workspace: NotificationCenter = NSWorkspace.shared.notificationCenter,
        inFront: NSRunningApplication? = NSWorkspace.shared.frontmostApplication
    ) {
        stop()
        note(inFront)
        let token = workspace.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] notification in
            let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            MainActor.assumeIsolated { self?.note(app) }
        }
        observer = (workspace, token)
    }

    func stop() {
        if let observer { observer.center.removeObserver(observer.token) }
        observer = nil
    }

    private func note(_ app: NSRunningApplication?) {
        // One that has quit is known by no process (-1), and so is this one before it is registered.
        guard let app, !app.isTerminated, app.processIdentifier != ProcessInfo.processInfo.processIdentifier
        else { return }
        self.app = app
    }

    /// Brings that app back to the front and calls `then` once it is there. When it has quit or
    /// does not come, nothing is called: a paste must not land anywhere else.
    func bringBack(
        activate: @MainActor (NSRunningApplication) -> Void = PasteTarget.activate,
        isInFront: @escaping @MainActor (NSRunningApplication) -> Bool = PasteTarget.isInFront,
        then: @escaping @MainActor () -> Void
    ) {
        guard let app, !app.isTerminated else { return }
        activate(app)
        wait(for: app, tries: 20, isInFront: isInFront, then: then)
    }

    private func wait(
        for app: NSRunningApplication, tries: Int,
        isInFront: @escaping @MainActor (NSRunningApplication) -> Bool, then: @escaping @MainActor () -> Void
    ) {
        guard tries > 0 else { return }
        // Also gives the app a moment to put the caret back where it was.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { [weak self] in
            if isInFront(app) {
                then()
            } else {
                self?.wait(for: app, tries: tries - 1, isInFront: isInFront, then: then)
            }
        }
    }

    static func activate(_ app: NSRunningApplication) {
        NSApp.yieldActivation(to: app)
        app.activate(from: .current)
    }

    static func isInFront(_ app: NSRunningApplication) -> Bool {
        NSWorkspace.shared.frontmostApplication?.processIdentifier == app.processIdentifier
    }
}
