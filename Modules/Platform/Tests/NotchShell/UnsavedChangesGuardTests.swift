import AppKit
import Testing
@testable import NotchShell

/// Closing a window with unsaved work.
@MainActor
@Suite struct UnsavedChangesGuardTests {
    private func closes(hasChanges: Bool, answer: UnsavedChangesGuard.Answer) -> (closes: Bool, asked: Int, saved: Int) {
        var asked = 0, saved = 0
        let guardian = UnsavedChangesGuard(
            hasChanges: { hasChanges }, save: { saved += 1 }, ask: { asked += 1; return answer })
        return (guardian.windowShouldClose(NSWindow()), asked, saved)
    }

    @Test func aWindowWithNothingToLoseClosesWithoutAQuestion() {
        #expect(closes(hasChanges: false, answer: .cancel) == (true, 0, 0))
    }

    @Test func unsavedWorkIsAskedAbout() {
        #expect(closes(hasChanges: true, answer: .discard) == (true, 1, 0))
        #expect(closes(hasChanges: true, answer: .cancel) == (false, 1, 0))
        // Saving closes the window itself, once it has gone through.
        #expect(closes(hasChanges: true, answer: .save) == (false, 1, 1))
    }
}

@MainActor
@Suite struct AccessibilityPermissionTests {
    @Test func aPermissionGivenLaterIsNoticed() {
        var isAllowed = false
        let permission = AccessibilityPermission(read: { isAllowed })
        #expect(!permission.isGranted)
        isAllowed = true
        permission.refresh()
        #expect(permission.isGranted)
    }
}

/// Nothing in the app is written smaller than `AraType.smallest`.
@Suite struct SmallestTypeTests {
    @Test func noTextIsSmallerThanTheSmallest() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let pattern = try NSRegularExpression(pattern: #"\.system\(size: ([0-9.]+)"#)
        var small: [String] = []
        for folder in ["Modules", "App/Sources"] {
            let files = FileManager.default.enumerator(at: root.appendingPathComponent(folder), includingPropertiesForKeys: nil)
            while let file = files?.nextObject() as? URL {
                // The picture of the notch in Settings draws its letters to scale: they are not for reading.
                guard file.pathExtension == "swift", file.lastPathComponent != "NotchLayoutEditor.swift" else { continue }
                let text = try String(contentsOf: file, encoding: .utf8)
                for match in pattern.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
                    guard let range = Range(match.range(at: 1), in: text), let size = Double(text[range]),
                          size < AraType.smallest else { continue }
                    small.append("\(file.lastPathComponent): \(size)")
                }
            }
        }
        #expect(small.isEmpty)
    }
}
