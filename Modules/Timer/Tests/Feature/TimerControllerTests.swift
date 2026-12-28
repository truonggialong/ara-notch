import Foundation
import NotchCore
import Testing
import TimerCore
@testable import NotchShell
@testable import TimerFeature

/// Countdowns across launches, and one too many.
@MainActor
@Suite struct TimerControllerTests {
    private func makeController(_ defaults: InMemoryDefaults) -> (TimerController, NotchController) {
        let notch = NotchController(
            settings: ShellSettings(store: ShellSettingsStore(defaults: InMemoryDefaults())),
            shortcuts: ShortcutCenter(store: ShortcutStore(defaults: InMemoryDefaults())))
        return (TimerController(settings: TimerSettings(store: TimerSettingsStore(defaults: defaults)), notch: notch), notch)
    }

    /// Changing the language opened the app again and the countdown was gone.
    @Test func aCountdownUnderWayIsThereWhenTheAppIsOpenedAgain() throws {
        let defaults = InMemoryDefaults()
        let (before, _) = makeController(defaults)
        before.start(seconds: 600)
        let (after, _) = makeController(defaults)
        after.restoreCountdowns()
        let entry = try #require(after.viewModel.board.entries.first)
        #expect(abs(entry.timer.remaining(at: Date()) - 600) < 5)
    }

    @Test func aCountdownStoppedIsNotBroughtBack() throws {
        let defaults = InMemoryDefaults()
        let (before, _) = makeController(defaults)
        before.start(seconds: 600)
        before.viewModel.onCancel?(try #require(before.viewModel.board.entries.first?.id))
        let (after, _) = makeController(defaults)
        after.restoreCountdowns()
        #expect(after.viewModel.board.entries.isEmpty)
    }

    @Test func oneTooManySaysHowManyFit() {
        let (controller, notch) = makeController(InMemoryDefaults())
        for _ in 0..<TimerBoard.capacity { controller.start(seconds: 600) }
        #expect(notch.viewModel.problem == nil)
        controller.start(seconds: 600)
        #expect(notch.viewModel.problem != nil)
        #expect(controller.viewModel.board.entries.count == TimerBoard.capacity)
    }
}
