import AppKit
import SwiftUI
import Testing
@testable import ClipboardFeature
@testable import NotchShell

/// A paste asked for in the Library landed in the Library's own search field.
@MainActor
@Suite struct PasteTargetTests {
    private func anotherApp() throws -> NSRunningApplication {
        try #require(NSWorkspace.shared.runningApplications.first {
            $0.processIdentifier != ProcessInfo.processInfo.processIdentifier && !$0.isTerminated
        })
    }

    @Test func rememberTheAppBeforeThisOne() throws {
        let other = try anotherApp(), workspace = NotificationCenter()
        let target = PasteTarget()
        target.start(workspace: workspace, inFront: .current)
        #expect(target.app == nil)
        for app in [other, .current] {
            workspace.post(
                name: NSWorkspace.didActivateApplicationNotification, object: nil,
                userInfo: [NSWorkspace.applicationUserInfoKey: app])
        }
        #expect(target.app == other)
        target.stop()
    }

    @Test func pastesOnlyOnceThatAppIsInFront() async throws {
        let target = PasteTarget()
        target.start(workspace: NotificationCenter(), inFront: try anotherApp())
        var events: [String] = [], looks = 0
        await withCheckedContinuation { done in
            target.bringBack(activate: { _ in events.append("activate") }, isInFront: { _ in
                looks += 1
                events.append("look")
                return looks == 3
            }, then: {
                events.append("paste")
                done.resume()
            })
        }
        #expect(events == ["activate", "look", "look", "look", "paste"])
    }

    @Test func pastesNowhereWithoutAnAppToGoBackTo() {
        PasteTarget().bringBack(activate: { _ in Issue.record("activated") }, then: { Issue.record("pasted") })
    }
}

/// "Bấm để dán" on the overview's small tile was cut short by the time beside it.
@MainActor
@Suite struct ClipboardWidgetFootTests {
    private func width(_ view: some View) -> CGFloat { NSHostingView(rootView: view.fixedSize()).fittingSize.width }

    @Test func theTimeGivesWayToTheAction() {
        let action = width(Text(L10n.string("widget.clipboard.paste")).font(.system(size: 10.5)))
        let both = width(ClipboardWidgetFoot(time: "12 phút trước"))
        #expect(both > action + 20)
        // A tile with room for the action alone shows it at its full size, on one line.
        func picture(time: String) -> Data? {
            ImageRenderer(content: ClipboardWidgetFoot(time: time).frame(width: action + 1)).nsImage?.tiffRepresentation
        }
        #expect(picture(time: "12 phút trước") != nil)
        #expect(picture(time: "12 phút trước") == picture(time: "3 ngày trước"))
    }
}
