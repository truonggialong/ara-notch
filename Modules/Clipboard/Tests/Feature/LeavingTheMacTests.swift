import AppKit
import ClipboardCore
import NotchCore
import Testing
@testable import ClipboardFeature
@testable import NotchShell

/// A controller over a history of its own in a temporary folder; nothing reaches the user's.
@MainActor
func withClipboardController(_ body: (ClipboardController) throws -> Void) throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent("aranotch-tests-\(UUID().uuidString)")
    let pasteboard = NSPasteboard(name: NSPasteboard.Name("aranotch-tests-\(UUID().uuidString)"))
    defer {
        pasteboard.releaseGlobally()
        try? FileManager.default.removeItem(at: directory)
    }
    let notch = NotchController(
        settings: ShellSettings(store: ShellSettingsStore(defaults: InMemoryDefaults())),
        shortcuts: ShortcutCenter(store: ShortcutStore(defaults: InMemoryDefaults())))
    try body(ClipboardController(
        directory: directory, settings: ClipboardSettings(store: ClipboardSettingsStore(defaults: InMemoryDefaults())),
        notch: notch, pasteboard: pasteboard))
}

/// Locked boards that are open when the user walks away.
@MainActor
@Suite struct LeavingTheMacTests {
    private static let source = ClipSource(bundleID: nil, appName: nil)

    @Test func openBoardsAreLockedAtOnce() throws {
        try withClipboardController { controller in
            controller.capture(.text("mã két sắt"), source: Self.source)
            #expect(controller.createBoard(name: "Riêng", symbolName: "lock"))
            controller.pin(itemID: try #require(controller.newestItemIDs.first), toBoardNamed: "Riêng")
            controller.seedVault(passcode: "123456", lockingBoardNamed: "Riêng")
            #expect(controller.unlockVault(passcode: "123456"))
            controller.selectBoard(named: "Riêng")
            #expect(controller.viewModel.boardItems.map(\.text) == ["mã két sắt"])

            controller.lockVaultOnLeaving()
            #expect(controller.viewModel.vaultState == .locked)
            #expect(controller.viewModel.boardItems.isEmpty)
        }
    }

    @Test func everyWayOfLeavingIsNoticed() {
        let workspace = NotificationCenter(), system = NotificationCenter()
        let triggers = VaultLockTriggers()
        var times = 0
        triggers.start(workspace: workspace, system: system) { times += 1 }
        VaultLockTriggers.workspaceNames.forEach { workspace.post(name: $0, object: nil) }
        #expect(times == 3)
        system.post(name: VaultLockTriggers.screenLocked, object: nil)
        #expect(times == 4)
        triggers.stop()
        workspace.post(name: NSWorkspace.willSleepNotification, object: nil)
        #expect(times == 4)
    }

    @Test func aPasscodeThatWasNeverKeptCountsAsForgotten() throws {
        try withClipboardController { #expect($0.forgetSavedPasscode()) }
    }
}

/// What other clipboard managers are told about a clip put on the pasteboard.
@MainActor
@Suite struct ConcealedCopyTests {
    private func types(encrypted: Bool, kind: ClipKind = .text, text: String = "bí mật") -> (types: [String], text: String?) {
        let pasteboard = NSPasteboard(name: NSPasteboard.Name("aranotch-tests-\(UUID().uuidString)"))
        defer { pasteboard.releaseGlobally() }
        let item = ClipItem(
            id: 1, kind: kind, text: text, blobName: nil, isEncrypted: encrypted,
            source: ClipSource(bundleID: nil, appName: nil), createdAt: Date(), lastUsedAt: Date(), byteSize: 6)
        #expect(PasteboardWriter.write(item, imageData: nil, to: pasteboard))
        return (PasteboardReader.types(of: pasteboard), pasteboard.string(forType: .string))
    }

    @Test func aClipFromALockedBoardIsMarkedSecret() {
        let copy = types(encrypted: true)
        #expect(copy.types.contains("org.nspasteboard.ConcealedType"))
        #expect(copy.text == "bí mật")
        #expect(types(encrypted: true, kind: .file, text: "/tmp").types.contains("org.nspasteboard.ConcealedType"))
    }

    @Test func anOrdinaryClipIsNot() {
        #expect(!types(encrypted: false).types.contains("org.nspasteboard.ConcealedType"))
    }
}

/// The history on the page after single clips change, without reading all of it again.
@MainActor
@Suite struct HistoryUpdateTests {
    private static let source = ClipSource(bundleID: nil, appName: nil)

    @Test func copyingAnOldClipAgainMovesItToTheTop() throws {
        try withClipboardController { controller in
            for text in ["một", "hai", "ba"] { controller.capture(.text(text), source: Self.source) }
            #expect(controller.viewModel.items.map(\.text) == ["ba", "hai", "một"])
            controller.capture(.text("một"), source: Self.source)
            #expect(controller.viewModel.items.map(\.text) == ["một", "ba", "hai"])
        }
    }

    @Test func aDeletedClipComesBackWhenUndone() throws {
        try withClipboardController { controller in
            for text in ["một", "hai"] { controller.capture(.text(text), source: Self.source) }
            controller.viewModel.onDelete?(controller.viewModel.items[0])
            #expect(controller.viewModel.items.map(\.text) == ["một"])
            controller.viewModel.onUndoDelete?()
            #expect(controller.viewModel.items.map(\.text) == ["hai", "một"])
        }
    }
}
