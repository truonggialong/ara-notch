import Carbon.HIToolbox
import Foundation
import Testing
@testable import NotchShell

@MainActor
@Suite struct KeyboardLayoutTests {
    private func layout(_ id: String) throws -> TISInputSource {
        let wanted = [kTISPropertyInputSourceID as String: id] as CFDictionary
        // Every layout macOS has, whether or not the user turned it on.
        let found = TISCreateInputSourceList(wanted, true)?.takeRetainedValue() as? [TISInputSource]
        return try #require(found?.first)
    }

    @Test(arguments: [
        ("com.apple.keylayout.US", UInt16(9), UInt16(8)),
        // The keys that are "." and "I" on an American keyboard.
        ("com.apple.keylayout.Dvorak", 47, 34),
        // Goes back to the American places while Command is held.
        ("com.apple.keylayout.DVORAK-QWERTYCMD", 9, 8),
        ("com.apple.keylayout.French", 9, 8),
    ])
    func pasteAndCopyAreSentWithTheKeyOfTheLayout(id: String, paste: UInt16, copy: UInt16) throws {
        let source = try layout(id)
        #expect(KeyboardLayout.keyCode(for: "v", in: source) == paste)
        #expect(KeyboardLayout.keyCode(for: "c", in: source) == copy)
    }
}

/// Files written for Quick Look hold what the user copied.
@MainActor
@Suite(.serialized) struct QuickLookFilesTests {
    @Test func onlyTheFileOnShowIsOnTheDiskAndItGoes() throws {
        let first = try #require(AraQuickLook.temporaryFile(named: "một.txt", holding: Data("a".utf8)))
        let second = try #require(AraQuickLook.temporaryFile(named: "hai.txt", holding: Data("b".utf8)))
        #expect(!FileManager.default.fileExists(atPath: first.path))
        #expect(try Data(contentsOf: second) == Data("b".utf8))
        AraQuickLook.removeTemporaryFiles()
        #expect(!FileManager.default.fileExists(atPath: AraQuickLook.temporaryFolder.path))
    }
}

/// The sentences macOS shows when it asks for a permission.
@Suite struct PermissionSentencesTests {
    @Test(arguments: ["vi", "en"]) func everySentenceIsInBothLanguages(language: String) throws {
        let resources = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("App/Resources")
        let info = try #require(NSDictionary(contentsOf: resources.appendingPathComponent("Info.plist")) as? [String: Any])
        let asked = info.filter { $0.key.hasSuffix("UsageDescription") }
        #expect(!asked.isEmpty)
        let strings = try #require(
            NSDictionary(contentsOf: resources.appendingPathComponent("\(language).lproj/InfoPlist.strings")) as? [String: String])
        #expect(Set(strings.keys) == Set(asked.keys))
        if language == "en" {
            for (key, sentence) in asked { #expect(strings[key] == sentence as? String) }
        }
    }
}
