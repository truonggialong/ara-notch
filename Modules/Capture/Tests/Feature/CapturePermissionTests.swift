import CaptureCore
import Foundation
import NotchCore
import NotchShell
import Testing
@testable import CaptureFeature

@MainActor
@Suite struct CapturePermissionTests {
    @Test func nothingIsCapturedWhileItIsNotAllowed() {
        let controller = CaptureController(
            settings: CaptureSettings(store: CaptureSettingsStore(defaults: InMemoryDefaults())),
            shortcuts: ShortcutCenter(store: ShortcutStore(defaults: InMemoryDefaults())))
        var asked = 0
        controller.isAllowedToCapture = {
            asked += 1
            return false
        }
        controller.capture()
        controller.captureText()
        controller.captureScrolling()
        #expect(asked == 3)
        #expect(!controller.isCapturing)
    }

    /// Without Accessibility the page does not scroll and the picture was a single frame.
    @Test func aScrollingCaptureDoesNotBeginWhenThePageCannotBeScrolled() {
        let controller = CaptureController(
            settings: CaptureSettings(store: CaptureSettingsStore(defaults: InMemoryDefaults())),
            shortcuts: ShortcutCenter(store: ShortcutStore(defaults: InMemoryDefaults())))
        controller.isAllowedToCapture = { true }
        var asked = 0
        controller.isAllowedToScroll = {
            asked += 1
            return false
        }
        controller.captureScrolling()
        #expect(asked == 1)
        #expect(!controller.isCapturing)
    }
}
