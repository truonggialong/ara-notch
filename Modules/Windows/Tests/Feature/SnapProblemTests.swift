import Testing
@testable import NotchShell
@testable import WindowsFeature

/// Why a window did not go where it was sent.
@MainActor
@Suite struct SnapProblemTests {
    @Test func aWindowThatMovedSaysNothing() {
        #expect(WindowsController.problem(for: .done) == nil)
    }

    @Test func onlyTheMissingPermissionHasANextStep() throws {
        let missing = try #require(WindowsController.problem(for: .noPermission))
        #expect(missing.sign.rows.count == 2)
        for outcome in [WindowMover.Outcome.noWindow, .refused] {
            #expect(try #require(WindowsController.problem(for: outcome)).sign.rows.count == 1)
        }
    }
}
