import AppKit
import Testing
@testable import NotchShell

/// A question asked while the notch is open must not be under it.
@MainActor
@Suite struct AlertInFrontTests {
    @Test func anAlertIsInFrontOfTheNotchAndItsLabels() {
        let alert = NSAlert()
        alert.raiseAboveNotch()
        #expect(alert.window.level.rawValue > NotchPanel().level.rawValue + 1)
    }
}
