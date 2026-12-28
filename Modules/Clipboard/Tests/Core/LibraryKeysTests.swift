import Testing
@testable import ClipboardCore

/// Moving along the Library with the arrow keys.
@Suite struct LibraryKeysTests {
    private let order: [Int64] = [10, 11, 12, 13, 14, 15, 16]

    @Test func theRowHoldsAsManyCardsAsTheGridPutsInIt() {
        #expect(LibraryKeys.columns(width: 440, cardWidth: 128, spacing: 10) == 3)
        #expect(LibraryKeys.columns(width: 404, cardWidth: 128, spacing: 10) == 3)
        #expect(LibraryKeys.columns(width: 403, cardWidth: 128, spacing: 10) == 2)
        #expect(LibraryKeys.columns(width: 0, cardWidth: 128, spacing: 10) == 1)
    }

    @Test func upAndDownGoARowLeftAndRightGoACard() {
        #expect(LibraryKeys.step(keyCode: 125, columns: 3) == 3)
        #expect(LibraryKeys.step(keyCode: 126, columns: 3) == -3)
        #expect(LibraryKeys.step(keyCode: 124, columns: 3) == 1)
        #expect(LibraryKeys.step(keyCode: 123, columns: 3) == -1)
        // In the list there is nothing to the side.
        #expect(LibraryKeys.step(keyCode: 124, columns: 1) == nil)
        #expect(LibraryKeys.step(keyCode: 0, columns: 3) == nil)
    }

    @Test func theFirstArrowMovesOnFromTheClipShown() {
        var selection = ClipMultiSelection()
        selection.move(by: 1, in: order)
        #expect(selection.ids == [11])
    }

    @Test func aStepPastTheEndStays() {
        var selection = ClipMultiSelection()
        selection.click(15, in: order)
        selection.move(by: 3, in: order)
        #expect(selection.ids == [15])
        selection.click(10, in: order)
        selection.move(by: -1, in: order)
        #expect(selection.ids == [10])
        selection.move(by: 1, in: [])
        #expect(selection.ids == [10])
    }

    @Test func withShiftTheRangeGrowsAndShrinksFromWhereItBegan() {
        var selection = ClipMultiSelection()
        selection.click(12, in: order)
        selection.move(by: 1, in: order, extending: true)
        selection.move(by: 1, in: order, extending: true)
        #expect(selection.ids == [12, 13, 14])
        selection.move(by: -1, in: order, extending: true)
        #expect(selection.ids == [12, 13])
    }
}
