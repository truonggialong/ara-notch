import Foundation
import Testing
@testable import ClipboardCore

private func date(_ seconds: TimeInterval) -> Date { Date(timeIntervalSince1970: seconds) }
private let source = ClipSource(bundleID: "com.apple.Notes", appName: "Notes")
private let picture = Data("PNG-ẢNH-BÍ-MẬT-0123456789".utf8)

/// A store on disk with one open board and the vault set up and unlocked.
private func withBoard(_ body: (ClipboardStore, ClipBoard, URL) throws -> Void) throws {
    let directory = FileManager.default.temporaryDirectory
        .appendingPathComponent("aranotch-vault-safety-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: directory) }
    let store = try ClipboardStore(directory: directory)
    let board = try store.createBoard(name: "Riêng tư", symbolName: "pin", at: date(1))
    try store.createVault(passcode: "1234")
    try body(store, board, directory)
}

private func pinned(_ content: ClipContent, on board: ClipBoard, in store: ClipboardStore, at seconds: TimeInterval) throws -> ClipItem {
    let item = try #require(try store.add(content, source: source, at: date(seconds)))
    try store.pin(itemID: item.id, toBoard: board.id, at: date(seconds))
    return item
}

private func isOnDisk(_ needle: String, in directory: URL) -> Bool {
    let files = FileManager.default.enumerator(at: directory, includingPropertiesForKeys: nil)?.allObjects as? [URL] ?? []
    return files.contains { (try? Data(contentsOf: $0))?.range(of: Data(needle.utf8)) != nil }
}

private func blobs(in directory: URL) -> [String] {
    ((try? FileManager.default.contentsOfDirectory(atPath: directory.appendingPathComponent("blobs").path)) ?? []).sorted()
}

@Suite struct VaultTitleAndRecognizedTextTests {
    @Test func theTitleAndTheTextOfAPictureAreEncryptedToo() throws {
        try withBoard { store, board, directory in
            let text = try pinned(.text("nội dung"), on: board, in: store, at: 2)
            let image = try pinned(.image(picture), on: board, in: store, at: 3)
            try store.setTitle(id: text.id, title: "TEN-BI-MAT")
            try store.setRecognizedText(id: image.id, text: "CHU-TRONG-ANH")
            try store.setBoardLocked(id: board.id, true)
            #expect(!isOnDisk("TEN-BI-MAT", in: directory))
            #expect(!isOnDisk("CHU-TRONG-ANH", in: directory))

            let items = try store.items(inBoard: board.id)
            #expect(items.first { $0.id == text.id }?.title == "TEN-BI-MAT")
            #expect(items.first { $0.id == image.id }?.recognizedText == "CHU-TRONG-ANH")

            try store.setBoardLocked(id: board.id, false)
            try #expect(store.item(id: text.id)?.title == "TEN-BI-MAT")
            try #expect(store.item(id: image.id)?.recognizedText == "CHU-TRONG-ANH")
        }
    }

    @Test func namingAVaultClipKeepsTheNameEncrypted() throws {
        try withBoard { store, board, directory in
            let text = try pinned(.text("nội dung"), on: board, in: store, at: 2)
            try store.setBoardLocked(id: board.id, true)
            try store.setTitle(id: text.id, title: "TEN-MOI")
            #expect(!isOnDisk("TEN-MOI", in: directory))
            try #expect(store.items(inBoard: board.id).first?.title == "TEN-MOI")
            store.lockVault()
            #expect(throws: ClipboardStoreError.vaultLocked) { try store.setTitle(id: text.id, title: "x") }
        }
    }

    /// What versions up to 1.1.0 left behind: title, recognised text and a late preview in the clear.
    @Test func unlockingSealsWhatOlderVersionsLeftInTheClear() throws {
        try withBoard { store, board, directory in
            let link = try pinned(.text("https://example.com/x"), on: board, in: store, at: 2)
            let image = try pinned(.image(picture), on: board, in: store, at: 3)
            try store.setBoardLocked(id: board.id, true)
            store.lockVault()
            let preview = Data("ANH-XEM-TRUOC".utf8)
            try preview.write(to: directory.appendingPathComponent("blobs/v:abc.preview"))
            try store.database.execute(
                "UPDATE items SET title = 'TEN-CU', link_title = 'TRANG-CU', link_image_blob = 'v:abc.preview' WHERE id = ?",
                [.integer(link.id)])
            try store.database.execute("UPDATE items SET ocr_text = 'CHU-CU' WHERE id = ?", [.integer(image.id)])

            try store.unlockVault(passcode: "1234")
            for needle in ["TEN-CU", "TRANG-CU", "CHU-CU", "ANH-XEM-TRUOC"] {
                #expect(!isOnDisk(needle, in: directory), "\(needle) is still on disk")
            }
            let items = try store.items(inBoard: board.id)
            let sealed = try #require(items.first { $0.id == link.id })
            #expect(sealed.title == "TEN-CU")
            #expect(sealed.linkTitle == "TRANG-CU")
            #expect(store.linkImageData(for: sealed) == preview)
            #expect(items.first { $0.id == image.id }?.recognizedText == "CHU-CU")
        }
    }
}

@Suite struct VaultLateResultTests {
    @Test func aPreviewOrRecognisedTextThatComesAfterLockingIsDropped() throws {
        try withBoard { store, board, directory in
            let link = try pinned(.text("https://example.com/x"), on: board, in: store, at: 2)
            let image = try pinned(.image(picture), on: board, in: store, at: 3)
            _ = try pinned(.text("khác"), on: board, in: store, at: 4)
            try store.setBoardLocked(id: board.id, true)

            try store.setLinkPreview(id: link.id, title: "TRANG-MUON", imageData: Data("ANH-MUON".utf8), at: date(5))
            try store.setRecognizedText(id: image.id, text: "CHU-MUON")
            for needle in ["TRANG-MUON", "ANH-MUON", "CHU-MUON"] {
                #expect(!isOnDisk(needle, in: directory))
            }
            try #expect(store.items(inBoard: board.id).count == 3)
            try store.setBoardLocked(id: board.id, false)
            try #expect(store.items().count == 3)
        }
    }

    @Test func oneUnreadableClipDoesNotHideTheRest() throws {
        try withBoard { store, board, _ in
            let good = try pinned(.text("đọc được"), on: board, in: store, at: 2)
            let bad = try pinned(.text("hỏng"), on: board, in: store, at: 3)
            try store.setBoardLocked(id: board.id, true)
            try store.database.execute("UPDATE items SET text = 'hỏng' WHERE id = ?", [.integer(bad.id)])

            let items = try store.items(inBoard: board.id)
            #expect(items.map(\.id) == [bad.id, good.id])
            #expect(items.map(\.isUnreadable) == [true, false])
            #expect(items.last?.text == "đọc được")

            // The lock stays, with every clip as it was, until the broken one is deleted.
            #expect(throws: ClipboardStoreError.unreadableClip) { try store.setBoardLocked(id: board.id, false) }
            try #expect(store.boards().first?.isLocked == true)
            try #expect(store.items().isEmpty)
            #expect(throws: ClipboardStoreError.unreadableClip) { try store.deleteBoard(id: board.id) }
            try #expect(store.boards().count == 1)
            try store.delete(id: bad.id)
            try store.setBoardLocked(id: board.id, false)
            try #expect(store.items().map(\.text) == ["đọc được"])
        }
    }
}

@Suite struct VaultInterruptionTests {
    /// Refuses the change of the clip with this id, as a full disk would in the middle of the work.
    private func refuseUpdates(of id: Int64, in store: ClipboardStore, _ body: () throws -> Void) throws {
        try store.database.execute(
            "CREATE TRIGGER refuse BEFORE UPDATE ON items WHEN OLD.id = \(id) BEGIN SELECT RAISE(ABORT, 'disk full'); END")
        try body()
        try store.database.execute("DROP TRIGGER refuse")
    }

    @Test func aLockThatFailsLeavesEverythingAsItWas() throws {
        try withBoard { store, board, directory in
            let first = try pinned(.text("một"), on: board, in: store, at: 2)
            let image = try pinned(.image(picture), on: board, in: store, at: 3)
            let files = blobs(in: directory)
            // The board lists newest first, so the picture is encrypted before the text is refused.
            try refuseUpdates(of: first.id, in: store) {
                #expect(throws: (any Error).self) { try store.setBoardLocked(id: board.id, true) }
            }
            try #expect(store.boards().first?.isLocked == false)
            #expect(blobs(in: directory) == files)
            let after = try #require(try store.item(id: image.id))
            #expect(!after.isEncrypted)
            #expect(store.imageData(for: after) == picture)

            try store.setBoardLocked(id: board.id, true)
            try #expect(store.items(inBoard: board.id).count == 2)
        }
    }

    @Test func anUnlockThatFailsLeavesNothingInTheClear() throws {
        try withBoard { store, board, directory in
            let first = try pinned(.text("một"), on: board, in: store, at: 2)
            _ = try pinned(.image(picture), on: board, in: store, at: 3)
            try store.setBoardLocked(id: board.id, true)
            let files = blobs(in: directory)
            try refuseUpdates(of: first.id, in: store) {
                #expect(throws: (any Error).self) { try store.setBoardLocked(id: board.id, false) }
            }
            try #expect(store.boards().first?.isLocked == true)
            #expect(blobs(in: directory) == files)
            #expect(!isOnDisk("PNG-ẢNH-BÍ-MẬT", in: directory))
            let image = try #require(try store.items(inBoard: board.id).first)
            #expect(store.imageData(for: image) == picture)
        }
    }

    /// A crash right after the rows were written: the plain file is still there, and goes at the next launch.
    @Test func aFileLeftByACrashIsDeletedAtTheNextLaunch() throws {
        try withBoard { store, board, directory in
            let image = try pinned(.image(picture), on: board, in: store, at: 3)
            let plainName = try #require(image.blobName)
            try store.setBoardLocked(id: board.id, true)
            try picture.write(to: directory.appendingPathComponent("blobs/\(plainName)"))
            try store.database.execute("INSERT INTO removed_blobs (name) VALUES (?)", [.text(plainName)])

            _ = try ClipboardStore(directory: directory)
            #expect(!isOnDisk("PNG-ẢNH-BÍ-MẬT", in: directory))
        }
    }

    @Test func aQueuedFileInUseAgainIsKept() throws {
        try withBoard { store, board, directory in
            let image = try pinned(.image(picture), on: board, in: store, at: 3)
            try store.database.execute(
                "INSERT INTO removed_blobs (name) VALUES (?)", [.text(try #require(image.blobName))])
            let reopened = try ClipboardStore(directory: directory)
            #expect(reopened.imageData(for: image) == picture)
        }
    }

    /// Copied again while the first copy is in the vault, then pinned to the locked board too.
    @Test func theSameContentLockedTwiceBecomesOneClip() throws {
        try withBoard { store, board, directory in
            let first = try pinned(.image(picture), on: board, in: store, at: 2)
            try store.setBoardLocked(id: board.id, true)
            let again = try pinned(.image(picture), on: board, in: store, at: 5)
            #expect(again.id != first.id)
            let items = try store.items(inBoard: board.id)
            #expect(items.map(\.id) == [first.id])
            #expect(store.imageData(for: items[0]) == picture)
            try #expect(store.items().isEmpty)
            #expect(!isOnDisk("PNG-ẢNH-BÍ-MẬT", in: directory))
        }
    }
}

@Suite struct InterruptedUpgradeTests {
    /// A version 1 store whose upgrade by an older AraNotch stopped after its first column.
    @Test func anUpgradeThatStoppedHalfwayIsFinished() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("aranotch-upgrade-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        do {
            let database = try SQLiteDatabase(path: directory.appendingPathComponent("clipboard.sqlite").path)
            try database.execute("""
                CREATE TABLE items (
                    id INTEGER PRIMARY KEY AUTOINCREMENT, kind TEXT NOT NULL, text TEXT NOT NULL,
                    blob_name TEXT, content_hash TEXT NOT NULL UNIQUE, source_bundle_id TEXT,
                    source_app_name TEXT, created_at REAL NOT NULL, last_used_at REAL NOT NULL,
                    byte_size INTEGER NOT NULL, rtf_blob TEXT)
                """)
            try database.execute(
                "INSERT INTO items (kind, text, content_hash, created_at, last_used_at, byte_size) VALUES ('text', 'cũ', 'h', 1, 1, 3)")
            try database.setUserVersion(1)
        }
        let store = try ClipboardStore(directory: directory)
        try #expect(store.items().map(\.text) == ["cũ"])
        try #expect(store.database.userVersion == ClipboardStore.schemaVersion)
    }
}
