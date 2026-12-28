import AppKit
import ApplicationServices
import Combine

/// Whether macOS lets this app use Accessibility, followed as it changes. macOS tells every app
/// when that list changes; coming back from System Settings is looked at too. No timer.
@MainActor
public final class AccessibilityPermission: ObservableObject {
    public static let shared = AccessibilityPermission()

    @Published public private(set) var isGranted: Bool
    private let read: () -> Bool
    private var observers: Set<AnyCancellable> = []

    init(read: @escaping () -> Bool = { AXIsProcessTrusted() }) {
        self.read = read
        isGranted = read()
        DistributedNotificationCenter.default().publisher(for: Notification.Name("com.apple.accessibility.api"))
            // The list is written a moment after the word goes out.
            .delay(for: .seconds(0.5), scheduler: DispatchQueue.main)
            .merge(with: NSWorkspace.shared.notificationCenter
                .publisher(for: NSWorkspace.didActivateApplicationNotification)
                .receive(on: DispatchQueue.main))
            .sink { [weak self] _ in MainActor.assumeIsolated { self?.refresh() } }
            .store(in: &observers)
    }

    public func refresh() {
        let now = read()
        if now != isGranted { isGranted = now }
    }

    /// Puts this app in the Accessibility list and opens it, so it only has to be switched on.
    public func openSettings() {
        _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }
}
