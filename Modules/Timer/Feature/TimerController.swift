import AppKit
import Combine
import NotchShell
import SwiftUI
import TimerCore

/// State the timer page renders from.
@MainActor
final class TimerViewModel: ObservableObject {
    @Published var board = TimerBoard()
    /// The page is showing the choice of a length although countdowns are under way.
    @Published var isAdding = false
    /// Refreshed every second while a countdown runs, so views redraw.
    @Published var now = Date()
    /// The countdown shown beside the closed notch: the one that ends soonest.
    @Published var resting: TimerBoard.Entry?

    /// What earlier countdowns were for.

    var onStart: ((Int) -> Void)?
    var onPause: ((Int) -> Void)?
    var onResume: ((Int) -> Void)?
    var onCancel: ((Int) -> Void)?
    var onExtend: ((Int, Int) -> Void)?

    /// True while the page shows the choice of a length.
    var isChoosing: Bool {
        board.entries.isEmpty || (isAdding && !board.isFull)
    }
}

/// Runs the countdowns: the notch page, the time beside the closed notch, and the alert at zero.
@MainActor
public final class TimerController {
    private static let activityID = "timer"
    /// The alert at zero has a place of its own: the time of the countdowns still running is
    /// at rest there and would otherwise take its place.
    private static let finishedActivityID = "timer.finished"

    private let settings: TimerSettings
    private let notch: NotchController
    let viewModel = TimerViewModel()
    private var ticker: Timer?

    public init(settings: TimerSettings, notch: NotchController) {
        self.settings = settings
        self.notch = notch
        viewModel.onStart = { [weak self] seconds in self?.start(seconds: TimeInterval(seconds)) }
        viewModel.onPause = { [weak self] id in self?.pause(id) }
        viewModel.onResume = { [weak self] id in self?.resume(id) }
        viewModel.onCancel = { [weak self] id in self?.cancel(id) }
        viewModel.onExtend = { [weak self] id, seconds in self?.extend(id, by: TimeInterval(seconds)) }
    }

    /// Takes up the countdowns that were under way when the app was last closed: to change the
    /// language, to update, or by a crash. Called once, when the notch is on screen.
    public func restoreCountdowns() {
        let kept = settings.board
        guard !kept.entries.isEmpty else { return }
        viewModel.board = kept.resumed(at: Date())
        if viewModel.board.hasRunning { startTicking() }
        refresh()
        keep()
    }

    /// Writes the countdowns down after each change, not every second: a running one is kept by
    /// the time it ends.
    private func keep() {
        settings.board = viewModel.board
        // A full page has a line under it that says so.
        notch.setSheetHeight(viewModel.board.isFull ? Self.fullSheetHeight : nil, forPage: "timer")
    }

    private static let sheetHeight: CGFloat = 200
    private static let fullSheetHeight: CGFloat = 218

    /// The countdown ending soonest, as a tile of the overview page.
    public func makeOverviewTile() -> AnyView {
        AnyView(TimerWidget(model: viewModel, settings: settings) { [weak notch] in
            notch?.selectPage(id: "timer")
        })
    }


    public func makePage() -> NotchPage {
        var page = NotchPage(
            id: "timer", titleKey: "page.timer.title", symbolName: "timer", hue: .mint
        ) { [viewModel, settings] in
            TimerPageView(model: viewModel, settings: settings)
        }
        // From the keyboard: Return starts, pauses and resumes; ⌫ stops; the arrows set the length.
        // With several countdowns the keys act on the first of them.
        page.keyHandler = { [weak self] key, isTyping in
            guard let self else { return false }
            if self.viewModel.isChoosing {
                switch key {
                case .confirm:
                    self.start(seconds: TimeInterval(self.settings.seconds))
                // Up and down mean nothing in the one-line label field, so they set the length even
                // while it has the caret; left and right move the caret there.
                case .up, .right where !isTyping:
                    self.settings.turn(.minutes, by: 1)
                case .down, .left where !isTyping:
                    self.settings.turn(.minutes, by: -1)
                case .escape where self.viewModel.isAdding:
                    self.viewModel.isAdding = false
                default:
                    return false
                }
                return true
            }
            guard let entry = self.viewModel.board.entries.first else { return false }
            switch (entry.timer.phase, key) {
            case (.running, .confirm), (.running, .space):
                self.pause(entry.id)
            case (.paused, .confirm), (.paused, .space):
                self.resume(entry.id)
            case (.running, .delete), (.paused, .delete), (.finished, .confirm), (.finished, .delete):
                self.cancel(entry.id)
            default:
                return false
            }
            return true
        }
        // The dial keeps the usual height; the row beside it needs less than the usual width.
        page.sheetSize = CGSize(width: 480, height: Self.sheetHeight)
        return page
    }

    public func makeSettingsSection() -> AnyView {
        AnyView(TimerSettingsSection(settings: settings))
    }

    /// Starts one more countdown, for what the label field says. With no room left it says how many fit.
    public func start(seconds: TimeInterval) {
        guard viewModel.board.add(duration: seconds, label: settings.trimmedLabel, at: Date()) != nil else {
            notch.report(NotchProblem(
                id: "timer.full", mark: L10n.string("page.timer.title"), title: L10n.string("problem.timer.full.title"),
                reason: String(format: L10n.string("problem.timer.full.reason"), TimerBoard.capacity)))
            return
        }
        // The next countdown is for something else.
        settings.label = ""
        viewModel.isAdding = false
        startTicking()
        refresh()
        keep()
    }

    private func pause(_ id: Int) {
        viewModel.board.pause(id, at: Date())
        refresh()
        keep()
    }

    private func resume(_ id: Int) {
        viewModel.board.resume(id, at: Date())
        startTicking()
        refresh()
        keep()
    }

    private func cancel(_ id: Int) {
        viewModel.board.remove(id)
        refresh()
        keep()
    }

    private func extend(_ id: Int, by seconds: TimeInterval) {
        viewModel.board.extend(id, by: seconds, at: Date())
        refresh()
        keep()
    }

    // MARK: - Ticking

    /// The 1 Hz timer exists only while a countdown runs; an idle app has no timer at all.
    private func startTicking() {
        stopTicking()
        let ticker = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
        ticker.tolerance = 0.05
        RunLoop.main.add(ticker, forMode: .common)
        self.ticker = ticker
    }

    private func stopTicking() {
        ticker?.invalidate()
        ticker = nil
    }

    private func refresh() {
        let now = Date()
        viewModel.now = now

        var board = viewModel.board
        let ended = board.tick(at: now)
        if board != viewModel.board { viewModel.board = board }
        if !ended.isEmpty { keep() }
        ended.forEach(finished)
        guard let soonest = viewModel.board.soonest(at: now) else {
            stopTicking()
            isResting = false
            notch.setRestingActivity(nil, id: Self.activityID)
            return
        }
        if viewModel.resting != soonest { viewModel.resting = soonest }

        // Rests beside the notch while a countdown runs. It is handed over once: its two sides
        // follow the page's own state every second, without the whole notch being set again.
        // Resting, it can be chosen over the music, or shown with it, one on each side.
        guard !isResting else { return }
        isResting = true
        notch.setRestingActivity(NotchLiveActivity(id: Self.activityID, priority: 1, duration: 0, pageID: "timer") { [viewModel] in
            RestingCountdownRing(model: viewModel)
        } trailing: { [viewModel] in
            RestingCountdownTime(model: viewModel)
        }, id: Self.activityID)
    }

    /// Whether the countdown is beside the notch now.
    private var isResting = false

    private func finished(_ entry: TimerBoard.Entry) {
        let label = entry.label
        AraHaptics.play(.finish)
        // An orange bell that rings, and the label the timer was given, if any: which one ended.
        notch.present(NotchLiveActivity(
            id: Self.finishedActivityID, priority: 3, duration: 6, pageID: "timer",
            glance: AraGlance(
                .bell, color: .timer, motion: .shake, value: label.isEmpty ? .ring(1) : .text(label), valueColor: .timer),
            detail: [L10n.string("timer.finished.short"), label].filter { !$0.isEmpty }.joined(separator: " · ")))
        if settings.soundEnabled {
            NSSound(named: "Glass")?.play()
        }
    }
}
