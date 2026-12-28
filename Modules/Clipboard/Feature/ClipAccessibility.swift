import ClipboardCore
import NotchShell
import SwiftUI

extension View {
    /// A clip as VoiceOver meets it: one button that says what the clip is, where it came from
    /// and when, and offers what else can be done with it. A row drawn by hand with a tap gesture
    /// is only text to VoiceOver.
    /// - Parameter press: what a click on the clip does.
    @MainActor
    func clipAccessibility(
        _ item: ClipItem, model: ClipboardViewModel, isSelected: Bool, press: @escaping @MainActor () -> Void
    ) -> some View {
        accessibilityElement(children: .ignore)
            .accessibilityLabel(ClipSpeech.label(of: item))
            .accessibilityValue(ClipSpeech.value(of: item, isPinned: model.isPinned(item)))
            .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
            .accessibilityAction { press() }
            .accessibilityAction(named: Text(L10n.string("clipboard.menu.copy"))) { model.onCopy?(item) }
            .accessibilityAction(named: Text(L10n.string("clipboard.menu.paste"))) { model.onPaste?(item) }
            .accessibilityAction(named: Text(L10n.string("clipboard.menu.delete"))) { model.onDelete?(item) }
    }
}

/// The words VoiceOver says for a clip.
@MainActor
enum ClipSpeech {
    static func label(of item: ClipItem) -> String {
        "\(L10n.string("library.kind.\(item.kind.rawValue)")): \(item.rowTitle)"
    }

    static func value(of item: ClipItem, isPinned: Bool) -> String {
        [item.source.appName, item.relativeTime, isPinned ? L10n.string("clipboard.accessibility.pinned") : nil]
            .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", ")
    }
}
