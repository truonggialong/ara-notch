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
}
