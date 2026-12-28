import AppKit
import Testing
@testable import NotesFeature

/// The text is kept as wide as its magnified clip view. Magnified widths differ in their last digit from one
/// scroll to the next, so asking for the very same number never ended and the app ran out of stack.
@MainActor @Suite struct NoteTextWidthTests {
    /// Sizes that never settled before; without the fix this test takes the whole run down.
    @Test(arguments: [(1.1, 12.33, 80), (1.1, 13.7, 120), (1.1, 15.07, 160), (1.1, 34.25, 160), (1.2, 6.85, 200)] as [(CGFloat, CGFloat, CGFloat)],
          [1, 60])
    func theWidthSettles(size: (magnification: CGFloat, width: CGFloat, height: CGFloat), lines: Int) {
        for style in [NSScroller.Style.overlay, .legacy] {
            let scroll = NSScrollView(frame: NSRect(x: 0, y: 0, width: 300, height: 200))
            scroll.hasVerticalScroller = true
            scroll.autohidesScrollers = true
            scroll.scrollerStyle = style
            let text = NoteTextView(frame: .zero)
            text.minSize = .zero
            text.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
            text.isVerticallyResizable = true
            text.isHorizontallyResizable = false
            text.autoresizingMask = [.width]
            text.textContainer?.widthTracksTextView = true
            text.string = Array(repeating: "Noi dung thu cua ghi chu", count: lines).joined(separator: "\n")
            scroll.documentView = text
            scroll.magnification = size.magnification
            text.fitClipWidth()
            scroll.setFrameSize(NSSize(width: size.width, height: size.height))
            scroll.layoutSubtreeIfNeeded()
            #expect(abs(text.frame.width - scroll.contentView.bounds.width) < 0.02)
        }
    }
}
