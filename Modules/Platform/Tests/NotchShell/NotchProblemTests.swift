import AppKit
import NotchCore
import Testing
@testable import NotchShell

/// What a request that could not be done looks like, and where it is said.
@MainActor
@Suite struct NotchProblemTests {
    private func makeNotch() -> NotchController {
        NotchController(
            settings: ShellSettings(store: ShellSettingsStore(defaults: InMemoryDefaults())),
            shortcuts: ShortcutCenter(store: ShortcutStore(defaults: InMemoryDefaults())))
    }

    @Test func aProblemSaysWhatWhyAndWhatNext() {
        let sign = NotchProblem(
            id: "x", mark: "Clipboard", title: "Not pasted", reason: "No permission",
            step: .init("Open Settings") {}).sign
        #expect(sign.mark == "Not pasted")
        #expect(sign.markDetail == "Clipboard")
        #expect(sign.rows.map(\.label) == ["No permission", "Open Settings"])
        // It warns, so it is never cut down to one line beside the notch.
        #expect(sign.brief == nil)
    }

    @Test func aProblemWithNoNextStepHasOneRow() {
        #expect(NotchProblem(id: "x", mark: "a", title: "b", reason: "c").sign.rows.count == 1)
    }

    @Test func theStepIsTakenOnceAndPutsTheProblemAway() throws {
        let notch = makeNotch()
        var taken = 0
        notch.report(NotchProblem(id: "x", mark: "a", title: "b", reason: "c", step: .init("d") { taken += 1 }))
        let shown = try #require(notch.viewModel.problem)
        shown.onClick?()
        #expect(taken == 1)
        #expect(notch.viewModel.problem == nil)
        #expect(notch.shownProblemID == nil)
    }

    @Test func aLaterProblemTakesThePlaceOfTheOneBefore() {
        let notch = makeNotch()
        notch.report(NotchProblem(id: "one", mark: "a", title: "b", reason: "c"))
        notch.report(NotchProblem(id: "two", mark: "a", title: "z", reason: "c"))
        #expect(notch.shownProblemID == "two")
        #expect(notch.viewModel.problem?.sign.mark == "z")
        notch.viewModel.onDismissProblem?()
        notch.endProblem()
        #expect(notch.viewModel.problem == nil)
    }
}

/// Every word of a problem must fit its line: a sign cuts longer ones with an ellipsis.
@Suite struct NotchProblemWordingTests {
    private static let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    @Test(arguments: ["vi", "en"]) @MainActor func theWordsFitTheSign(language: String) throws {
        let file = Self.root.appendingPathComponent("App/Resources/\(language).lproj/Localizable.strings")
        let strings = try #require(NSDictionary(contentsOf: file) as? [String: String])
        let problems = strings.filter { $0.key.hasPrefix("problem.") || $0.key.hasPrefix("calendar.failed.") }
        let titles = Set(["save", "delete", "complete", "reopen", "open"].map { "calendar.failed.\($0)" })
        #expect(!problems.isEmpty)
        for (key, text) in problems {
            let font = key.hasSuffix(".title") || titles.contains(key)
                ? NSFont.systemFont(ofSize: 13, weight: .semibold) : NSFont.systemFont(ofSize: 11.5, weight: .medium)
            // The longest number any of them is filled with.
            let filled = text.replacingOccurrences(of: "%d", with: "9")
            let width = (filled as NSString).size(withAttributes: [.font: font]).width
            #expect(width <= AraSign.maxTextWidth, "\(language) \(key): \(Int(width.rounded(.up))) points")
        }
    }

    @Test func bothLanguagesHaveTheSameProblems() throws {
        func keys(_ language: String) throws -> Set<String> {
            let file = Self.root.appendingPathComponent("App/Resources/\(language).lproj/Localizable.strings")
            return Set(try #require(NSDictionary(contentsOf: file) as? [String: String]).keys)
        }
        #expect(try keys("vi").symmetricDifference(keys("en")).isEmpty)
    }
}
