import Combine
import NotchShell

/// Whether the volume and brightness keys are taken over by the notch. That needs both the
/// setting and Accessibility permission, and follows both: the keys are taken as soon as the
/// permission is given, and handed back when it is taken away.
@MainActor
final class MediaKeySwitch: ObservableObject {
    /// The setting is on and the keys are still the system's, for want of permission.
    @Published private(set) var needsPermission = false
    private(set) var isActive = false
    private var isWanted = false
    private let permission: AccessibilityPermission
    private let start: () -> Bool
    private let stop: () -> Void
    private var watch: AnyCancellable?

    init(permission: AccessibilityPermission = .shared, start: @escaping () -> Bool, stop: @escaping () -> Void) {
        self.permission = permission
        self.start = start
        self.stop = stop
        watch = permission.$isGranted.dropFirst().removeDuplicates().sink { [weak self] isGranted in
            self?.apply(isGranted: isGranted)
        }
    }

    func set(_ isWanted: Bool) {
        self.isWanted = isWanted
        permission.refresh()
        apply(isGranted: permission.isGranted)
    }

    private func apply(isGranted: Bool) {
        stop()
        isActive = isWanted && isGranted && start()
        let needs = isWanted && !isActive
        if needs != needsPermission { needsPermission = needs }
    }
}
