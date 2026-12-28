import Foundation
import Testing
@testable import ClipboardCore

@Suite struct ImageTextQueueTests {
    /// A picture whose text could not be written down stayed the newest unread one, and was
    /// tried again without end.
    @Test func aPictureStillUnreadIsNotOfferedAgain() {
        let unread = [3, 2, 1].map { makeItem(id: $0, kind: .image) }
        var queue = ImageTextQueue()
        var offered: [Int64] = []
        for _ in 0..<10 {
            if let item = queue.next(unread: { Array(unread.prefix($0)) }) { offered.append(item.id) }
        }
        #expect(offered == [3, 2, 1])
    }

    @Test func aPictureCopiedLaterIsOffered() {
        var queue = ImageTextQueue()
        #expect(queue.next { _ in [makeItem(id: 1, kind: .image)] }?.id == 1)
        #expect(queue.next { Array([makeItem(id: 2, kind: .image), makeItem(id: 1, kind: .image)].prefix($0)) }?.id == 2)
    }

    @Test func aHistoryThatCannotBeReadOffersNothing() {
        var queue = ImageTextQueue()
        #expect(queue.next { _ in throw ClipboardStoreError.sqlite("disk") } == nil)
    }
}
