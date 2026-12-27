import ClipboardCore
import Foundation
import Testing
@testable import ClipboardFeature

@MainActor
@Suite struct EmptyListTests {
    private func clip(_ id: Int64, _ text: String, encrypted: Bool = false) -> ClipItem {
        ClipItem(
            id: id, kind: .text, text: text, blobName: nil, isEncrypted: encrypted, source: ClipSource(),
            createdAt: Date(), lastUsedAt: Date(), byteSize: 1)
    }

    /// Everything is on a locked board, so the plain history is empty while the board is not.
    @Test func anUnlockedBoardShowsItsClipsThoughTheHistoryIsEmpty() {
        let model = ClipboardViewModel()
        model.boardItems = [clip(1, "riêng", encrypted: true)]
        model.selectedBoardID = 7
        #expect(model.emptyList == nil)
        model.searchText = "không có"
        #expect(model.emptyList == .noResults)
    }

    @Test func eachEmptyListSaysWhichOneItIs() {
        let model = ClipboardViewModel()
        #expect(model.emptyList == .history)
        model.selectedBoardID = 7
        #expect(model.emptyList == .board)
        model.selectedBoardID = nil
        model.items = [clip(1, "a")]
        #expect(model.emptyList == nil)
        model.searchText = "zzz"
        #expect(model.emptyList == .noResults)
    }

    @Test func theLibraryNamesTheBoardThatIsEmpty() {
        let model = ClipboardViewModel()
        let library = LibraryModel()
        #expect(library.emptyList(of: model) == .history)
        model.boards = [ClipBoard(id: 7, name: "Riêng", symbolName: "pin", itemCount: 0, isLocked: true)]
        library.filter = .board(7)
        #expect(library.emptyList(of: model) == .board)
    }
}
