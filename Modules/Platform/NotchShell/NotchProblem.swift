import AppKit
import SwiftUI

/// Something the user asked for that could not be done. Every feature says so in the same form:
/// what did not happen, why, and, when there is one, the next step, which a click takes.
public struct NotchProblem {
    /// What the user can do about it.
    public struct Step {
        let label: String
        let action: @MainActor () -> Void

        public init(_ label: String, action: @escaping @MainActor () -> Void) {
            self.label = label
            self.action = action
        }

        /// Opens the Accessibility list of System Settings, where macOS keeps that permission.
        @MainActor
        public static var allowAccessibility: Step {
            Step(L10n.string("problem.step.accessibility")) { AccessibilityPermission.shared.openSettings() }
        }

        @MainActor
        public static func retry(_ action: @escaping @MainActor () -> Void) -> Step {
            Step(L10n.string("problem.step.retry"), action: action)
        }
    }

    /// Two problems with the same id do not stand in a row: the later takes the earlier's place.
    public let id: String
    /// Which feature speaks, by the name it has on screen.
    let mark: String
    let title: String
    let reason: String
    let step: Step?

    public init(id: String, mark: String, title: String, reason: String, step: Step? = nil) {
        self.id = id
        self.mark = mark
        self.title = title
        self.reason = reason
        self.step = step
    }

    /// Long enough to read three short lines and reach for the step.
    static let duration: TimeInterval = 6

    var sign: AraSign {
        AraSign(
            tone: .danger, icon: .pictogram(.crack, .warning), mark: title, markDetail: mark,
            rows: [AraSign.Row(reason)] + (step.map { [AraSign.Row($0.label)] } ?? []))
    }

    /// The same in one sentence, for VoiceOver.
    var spoken: String {
        [mark, title, reason].joined(separator: ". ")
    }
}

extension NotchController {
    /// Says that something could not be done, where the user is looking: at the foot of the page
    /// while the notch is open, out of the closed notch otherwise.
    public func report(_ problem: NotchProblem) {
        NSSound.beep()
        endProblem()
        var clicked: (@MainActor () -> Void)?
        if let step = problem.step {
            clicked = { [weak self] in
                self?.endProblem()
                step.action()
            }
        }
        shownProblemID = problem.id
        viewModel.problem = NotchViewModel.ShownProblem(sign: problem.sign, onClick: clicked)
        present(NotchLiveActivity(
            id: problem.id, priority: 2, duration: NotchProblem.duration, sign: problem.sign, onClick: clicked))
        let timer = Timer(timeInterval: NotchProblem.duration, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.endProblem() }
        }
        RunLoop.main.add(timer, forMode: .common)
        problemTimer = timer
        NSAccessibility.post(element: NSApp as Any, notification: .announcementRequested, userInfo: [
            .announcement: problem.spoken, .priority: NSAccessibilityPriorityLevel.high.rawValue,
        ])
    }

    /// Puts the problem away, in the page and beside the closed notch alike.
    func endProblem() {
        problemTimer?.invalidate()
        problemTimer = nil
        viewModel.problem = nil
        if let id = shownProblemID { dismissActivity(id: id) }
        shownProblemID = nil
    }
}
