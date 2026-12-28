import Testing
@testable import NotchShell
@testable import SystemEventsFeature

/// The volume keys taken over by the notch need Accessibility; the switch used to be lit without it.
@MainActor
@Suite struct MediaKeySwitchTests {
    @MainActor private final class Mac {
        var isAllowed = false
        var isTapped = false
        lazy var permission = AccessibilityPermission(read: { [unowned self] in isAllowed })
        lazy var keys = MediaKeySwitch(
            permission: permission, start: { [unowned self] in isTapped = true; return true },
            stop: { [unowned self] in isTapped = false })
    }

    @Test func withoutPermissionItSaysSoAndLeavesTheKeysAlone() {
        let mac = Mac()
        mac.keys.set(true)
        #expect(mac.keys.needsPermission)
        #expect(!mac.keys.isActive && !mac.isTapped)
    }

    @Test func thePermissionGivenLaterIsEnough() {
        let mac = Mac()
        mac.keys.set(true)
        mac.isAllowed = true
        mac.permission.refresh()
        #expect(mac.keys.isActive && mac.isTapped)
        #expect(!mac.keys.needsPermission)
    }

    @Test func thePermissionTakenAwayHandsTheKeysBack() {
        let mac = Mac()
        mac.isAllowed = true
        mac.keys.set(true)
        #expect(mac.keys.isActive)
        mac.isAllowed = false
        mac.permission.refresh()
        #expect(!mac.isTapped && mac.keys.needsPermission)
    }

    @Test func switchedOffItNeedsNothing() {
        let mac = Mac()
        mac.keys.set(true)
        mac.keys.set(false)
        #expect(!mac.keys.needsPermission)
        mac.isAllowed = true
        mac.permission.refresh()
        #expect(!mac.isTapped)
    }
}
