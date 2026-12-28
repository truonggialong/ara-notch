import CalendarCore
import Foundation
import NotchCore
@testable import NotchShell
import Testing
@testable import CalendarFeature

/// Adding an event or a reminder that cannot be saved. Nothing here reaches the real calendars.
@MainActor
@Suite struct AddingFailureTests {
    private func makeController() -> CalendarController {
        let notch = NotchController(
            settings: ShellSettings(store: ShellSettingsStore(defaults: InMemoryDefaults())),
            shortcuts: ShortcutCenter(store: ShortcutStore(defaults: InMemoryDefaults())))
        return CalendarController(
            settings: CalendarSettings(store: CalendarSettingsStore(defaults: InMemoryDefaults())), notch: notch)
    }

    @Test func anEventThatCannotBeSavedStaysInItsRow() throws {
        let controller = makeController()
        controller.writeEvent = { _, _ in .noAccess }
        let draft = EventDraft(title: "Họp nhóm", day: Date(), startMinutes: 600)
        controller.viewModel.eventDraft = draft
        controller.viewModel.onAddEvent?(draft)
        #expect(controller.viewModel.eventDraft == draft)
        #expect(controller.notch.viewModel.problem != nil)
    }

    @Test func aReminderThatCannotBeSavedStaysInItsRow() {
        let controller = makeController()
        let due = Date(timeIntervalSince1970: 1_800_000_000)
        controller.writeReminder = { _, _ in .noDefaultList }
        controller.viewModel.reminderDraft = "Gọi cho Lan"
        controller.viewModel.reminderDue = due
        controller.viewModel.onAddReminder?("Gọi cho Lan")
        #expect(controller.viewModel.reminderDraft == "Gọi cho Lan")
        #expect(controller.viewModel.reminderDue == due)
        #expect(controller.notch.viewModel.problem != nil)
    }

    /// The notice of an event that was not saved said "Reminders".
    @Test func theNoticeNamesWhatWasNotSaved() {
        #expect(CalendarController.failureMark(isEvent: true) == L10n.string("page.calendar.title"))
        #expect(CalendarController.failureMark(isEvent: false) == L10n.string("calendar.done.mark"))
    }

    /// Every key typed in a reminder's editor asked the calendar for the whole day again.
    @Test func typingInAReminderDoesNotReadTheCalendarAgain() async throws {
        let controller = makeController()
        var readings = 0
        controller.readEvents = { _, _ in
            readings += 1
            return []
        }
        for text in ["G", "Gọ", "Gọi", "Gọi L", "Gọi Lan"] {
            controller.viewModel.editing = ReminderDetail(
                id: "a", title: text, notes: "", due: nil, dueHasTime: false, repeats: .never, alertMinutes: nil,
                priority: .none, listID: "")
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(readings == 1)
    }
}
