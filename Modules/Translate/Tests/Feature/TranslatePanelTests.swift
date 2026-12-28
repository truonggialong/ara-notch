import Foundation
import NotchCore
import NotchShell
import Testing
import TranslateCore
@testable import TranslateFeature

/// The translation panel: closing it with Esc, and trying again. Nothing here reaches the service.
@MainActor
@Suite(.serialized) struct TranslatePanelTests {
    private func makeController() -> TranslateController {
        TranslateController(
            settings: TranslateSettings(store: TranslateSettingsStore(defaults: InMemoryDefaults())),
            shortcuts: ShortcutCenter(store: ShortcutStore(defaults: InMemoryDefaults())))
    }

    private func settle(_ controller: TranslateController) async {
        for _ in 0..<200 where controller.viewModel.phase == .working { try? await Task.sleep(for: .milliseconds(5)) }
    }

    @Test func escBelongsToThePanelOnlyWhileItShows() {
        let controller = makeController()
        controller.fetch = { _, _ in .failure(.offline) }
        #expect(!controller.isEscapeTaken)
        controller.translate("xin chào")
        #expect(controller.isEscapeTaken)
        controller.hidePanel()
        #expect(!controller.isEscapeTaken)
    }

    @Test func aFailedTranslationCanBeTriedAgain() async {
        let controller = makeController()
        var asked: [String] = []
        controller.fetch = { text, _ in
            asked.append(text)
            return .failure(.offline)
        }
        controller.translate("xin chào")
        await settle(controller)
        #expect(controller.viewModel.phase == .failed(.offline))
        controller.viewModel.onRetry?()
        #expect(controller.viewModel.phase == .working)
        await settle(controller)
        #expect(asked == ["xin chào", "xin chào"])
        controller.hidePanel()
    }

    @Test func aLanguageAskedForIsKeptWhenTryingAgain() async {
        let controller = makeController()
        var targets: [String] = []
        controller.fetch = { _, target in
            targets.append(target)
            return .failure(.refused)
        }
        controller.translate("hello")
        await settle(controller)
        controller.viewModel.onRetarget?("ja")
        await settle(controller)
        controller.viewModel.onRetry?()
        await settle(controller)
        #expect(targets.suffix(2) == ["ja", "ja"])
        controller.hidePanel()
    }
}
