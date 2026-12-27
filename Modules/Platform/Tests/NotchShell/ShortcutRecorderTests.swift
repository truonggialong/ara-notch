import AppKit
import Testing
@testable import NotchShell

/// Every global shortcut is off while keys are recorded, so recording must not outlive the field.
@MainActor
@Suite struct ShortcutRecorderTests {
    private final class State {
        var isRecording = false
    }

    private func recordingField() throws -> (NSWindow, ShortcutRecorder.RecorderField, State) {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 300, height: 100), styleMask: [.titled, .closable],
            backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let field = ShortcutRecorder.RecorderField(frame: NSRect(x: 0, y: 0, width: 130, height: 24))
        window.contentView?.addSubview(field)
        let state = State()
        field.onRecording = { state.isRecording = $0 }
        field.mouseDown(with: try #require(NSEvent.mouseEvent(
            with: .leftMouseDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber,
            context: nil, eventNumber: 0, clickCount: 1, pressure: 1)))
        #expect(state.isRecording)
        return (window, field, state)
    }

    @Test func recordingEndsWhenAnotherWindowOrAppTakesTheKeys() throws {
        let (window, _, state) = try recordingField()
        NotificationCenter.default.post(name: NSWindow.didResignKeyNotification, object: window)
        #expect(!state.isRecording)
    }

    @Test func recordingEndsWhenTheWindowCloses() throws {
        let (window, _, state) = try recordingField()
        window.close()
        #expect(!state.isRecording)
    }

    @Test func recordingEndsWhenTheFieldLeavesItsWindow() throws {
        let (_, field, state) = try recordingField()
        field.removeFromSuperview()
        #expect(!state.isRecording)
    }
}
