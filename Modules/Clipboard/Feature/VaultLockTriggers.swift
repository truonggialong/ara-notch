import AppKit

/// Says when the user has left the Mac: the screen is locked, the Mac or its display sleeps, or
/// another user takes over. Locked boards opened a moment before must not stay open then.
@MainActor
final class VaultLockTriggers {
    /// Sent by the system to every app when the screen is locked.
    static let screenLocked = Notification.Name("com.apple.screenIsLocked")
    static let workspaceNames = [
        NSWorkspace.willSleepNotification, NSWorkspace.screensDidSleepNotification,
        NSWorkspace.sessionDidResignActiveNotification,
    ]

    private var observers: [(center: NotificationCenter, token: NSObjectProtocol)] = []

    func start(
        workspace: NotificationCenter = NSWorkspace.shared.notificationCenter,
        system: NotificationCenter = DistributedNotificationCenter.default(),
        onLeave: @escaping @MainActor () -> Void
    ) {
        stop()
        let watched = Self.workspaceNames.map { (workspace, $0) } + [(system, Self.screenLocked)]
        observers = watched.map { center, name in
            // Delivered on the main thread, before a Mac about to sleep goes on.
            (center, center.addObserver(forName: name, object: nil, queue: .main) { _ in
                MainActor.assumeIsolated { onLeave() }
            })
        }
    }

    func stop() {
        observers.forEach { $0.center.removeObserver($0.token) }
        observers = []
    }
}
