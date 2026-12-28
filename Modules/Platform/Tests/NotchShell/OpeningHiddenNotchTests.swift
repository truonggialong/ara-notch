import NotchCore
import Testing
@testable import NotchShell

/// A page asked for from outside (New note, a shortcut) while the notch is put away.
@MainActor
@Suite struct OpeningHiddenNotchTests {
    private func makeNotch() -> NotchController {
        NotchController(
            settings: ShellSettings(store: ShellSettingsStore(defaults: InMemoryDefaults())),
            shortcuts: ShortcutCenter(store: ShortcutStore(defaults: InMemoryDefaults())))
    }

    @Test func openingANotchThatWasPutAwayBringsItBack() {
        let notch = makeNotch()
        notch.toggleHidden()
        #expect(notch.isHiddenByUser)
        notch.open()
        #expect(!notch.isHiddenByUser)
        #expect(notch.viewModel.isOpen)
    }

    /// The shortcut that opens the notch still leaves a hidden one alone, as before.
    @Test func theOpenShortcutLeavesAHiddenNotchAway() {
        let notch = makeNotch()
        notch.toggleHidden()
        notch.toggleOpen()
        #expect(notch.isHiddenByUser)
        #expect(!notch.viewModel.isOpen)
    }

    @Test func puttingAnOpenNotchAwayClosesIt() {
        let notch = makeNotch()
        notch.open()
        notch.toggleHidden()
        #expect(!notch.viewModel.isOpen)
    }
}
