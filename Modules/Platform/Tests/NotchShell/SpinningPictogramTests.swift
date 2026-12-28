import AppKit
import Testing
@testable import NotchShell

@MainActor
@Suite struct SpinningPictogramTests {
    /// Turned by the app, thirty times a second, the orbit laid the whole notch out each time.
    @Test func theSystemTurnsThePictureWhileItIsInAWindow() {
        let view = SpinningPictureView()
        #expect(view.turning.animationKeys() == nil)
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 40, height: 40), styleMask: .borderless, backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        window.contentView?.addSubview(view)
        let spin = view.turning.animation(forKey: "spin") as? CABasicAnimation
        #expect(spin?.repeatCount == .infinity)
        #expect((spin?.toValue as? Double ?? 0) < 0)
        view.removeFromSuperview()
        #expect(view.turning.animation(forKey: "spin") == nil)
    }

    @Test func thePointerGoesThroughToTheNotch() {
        let view = SpinningPictureView()
        view.frame = NSRect(x: 0, y: 0, width: 20, height: 20)
        #expect(view.hitTest(NSPoint(x: 10, y: 10)) == nil)
    }
}
