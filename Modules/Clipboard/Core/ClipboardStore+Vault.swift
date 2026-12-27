import Foundation

public enum VaultState: Equatable, Sendable {
    /// No passcode has been chosen yet.
    case notSetUp
    case locked
    case unlocked
}

/// The vault: one passcode protecting every locked board. Clips pinned to a locked board are
/// stored encrypted and belong to locked boards only; they never appear in the plain history.
extension ClipboardStore {
    public static let minPasscodeLength = 4

    func createVaultTable() throws {
        try database.execute("""
            CREATE TABLE IF NOT EXISTS vault (
                id INTEGER PRIMARY KEY CHECK (id = 1),
                salt TEXT NOT NULL,
                iterations INTEGER NOT NULL,
                wrapped_key TEXT NOT NULL
            )
            """)
        // Files no clip uses any more, listed in the same step that lets go of them and deleted
        // after it: a crash in between loses nothing and leaves nothing behind.
        try database.execute("CREATE TABLE IF NOT EXISTS removed_blobs (name TEXT PRIMARY KEY)")
    }

    // MARK: - Passcode

    public var vaultState: VaultState {
        if vaultKey != nil { return .unlocked }
        return ((try? vaultRecord()) ?? nil) == nil ? .notSetUp : .locked
    }

    /// Chooses the passcode. The vault is unlocked afterwards.
    public func createVault(passcode: String) throws {
        guard try vaultRecord() == nil else { throw ClipboardStoreError.vaultAlreadyExists }
        guard passcode.count >= Self.minPasscodeLength else { throw ClipboardStoreError.invalidPasscode }
        let vault = try VaultCrypto.makeVault(passcode: passcode)
        try write(vault.record)
        vaultKey = vault.key
    }

    public func unlockVault(passcode: String) throws {
        guard let record = try vaultRecord() else { throw ClipboardStoreError.vaultNotSetUp }
        vaultKey = try VaultCrypto.unlock(record, passcode: passcode)
        // Not a reason to refuse the unlock; what is left is tried again next time.
        try? sealWhatOlderVersionsLeft()
    }

    /// Forgets the data key; locked boards become unreadable until the next unlock.
    public func lockVault() {
        vaultKey = nil
    }

    /// Content is not re-encrypted: only the wrapping of the data key changes.
    public func changeVaultPasscode(from old: String, to new: String) throws {
        guard let record = try vaultRecord() else { throw ClipboardStoreError.vaultNotSetUp }
        guard new.count >= Self.minPasscodeLength else { throw ClipboardStoreError.invalidPasscode }
        try write(try VaultCrypto.rewrap(record, from: old, to: new))
    }

    private func vaultRecord() throws -> VaultRecord? {
        guard let row = try database.query("SELECT salt, iterations, wrapped_key FROM vault WHERE id = 1").first,
              let salt = row[0].string.flatMap({ Data(base64Encoded: $0) }),
              let iterations = row[1].int64,
              let wrappedKey = row[2].string.flatMap({ Data(base64Encoded: $0) })
        else { return nil }
        return VaultRecord(salt: salt, iterations: Int(iterations), wrappedKey: wrappedKey)
    }

    private func write(_ record: VaultRecord) throws {
        try database.execute(
            "INSERT OR REPLACE INTO vault (id, salt, iterations, wrapped_key) VALUES (1, ?, ?, ?)",
            [
                .text(record.salt.base64EncodedString()), .integer(Int64(record.iterations)),
                .text(record.wrappedKey.base64EncodedString()),
            ])
    }

    // MARK: - Locking boards

    /// Locks or unlocks a board. Both directions need the vault unlocked, because the board's
    /// clips are encrypted or decrypted on the spot.
    public func setBoardLocked(id: Int64, _ isLocked: Bool) throws {
        guard vaultKey != nil else { throw ClipboardStoreError.vaultLocked }
        guard try exists("boards", id: id), try isBoardLocked(id) != isLocked else { return }

        try vaultChange {
            try database.execute(
                "UPDATE boards SET is_locked = ? WHERE id = ?", [.integer(isLocked ? 1 : 0), .integer(id)])
            for item in try storedItems(inBoard: id) {
                if isLocked, !item.isEncrypted {
                    try encrypt(item)
                } else if !isLocked {
                    try releaseFromVaultIfUnheld(itemID: item.id)
                }
            }
        }
        if isLocked { compact() }
    }

    /// Rewrites the file, dropping pages that still held clips in the clear. Deleted content is
    /// overwritten anyway (`secure_delete`), so a disk too full for it does not undo the locking.
    private func compact() {
        try? database.execute("VACUUM")
    }

    /// One change to the vault, all of it or nothing. The files the change replaces are deleted
    /// only once the rows naming the new ones are safely written.
    func vaultChange(_ body: () throws -> Void) throws {
        writtenBlobs = []
        defer { writtenBlobs = [] }
        do {
            try database.transaction(body)
        } catch {
            writtenBlobs.forEach(removeBlob)
            throw error
        }
        removeQueuedBlobs()
    }

    private func queueBlobRemoval(_ names: [String]) throws {
        for name in names {
            try database.execute("INSERT OR IGNORE INTO removed_blobs (name) VALUES (?)", [.text(name)])
        }
    }

    /// Deletes the files let go of, except one a clip came to use again meanwhile.
    func removeQueuedBlobs() {
        let names = ((try? database.query("SELECT name FROM removed_blobs")) ?? []).compactMap { $0.first?.string }
        for name in names {
            guard let used = try? database.query(
                "SELECT 1 FROM items WHERE ? IN (blob_name, rtf_blob, html_blob, link_image_blob) LIMIT 1",
                [.text(name)])
            else { continue }
            if used.isEmpty { removeBlob(name) }
            if !used.isEmpty || !FileManager.default.fileExists(atPath: blobURL(name).path) {
                try? database.execute("DELETE FROM removed_blobs WHERE name = ?", [.text(name)])
            }
        }
    }

    /// Writes a file that is taken away again if the current change fails.
    private func writeBlob(_ data: Data, named name: String) throws {
        let isNew = !FileManager.default.fileExists(atPath: blobURL(name).path)
        do {
            try data.write(to: blobURL(name), options: .atomic)
        } catch {
            throw ClipboardStoreError.sqlite("cannot write file: \(error.localizedDescription)")
        }
        if isNew { writtenBlobs.append(name) }
    }

    /// A stored file; nil when there is none. A file that is there but cannot be read is an error,
    /// so nothing goes on to replace it.
    private func storedBlob(_ name: String) throws -> Data? {
        guard FileManager.default.fileExists(atPath: blobURL(name).path) else { return nil }
        do {
            return try Data(contentsOf: blobURL(name))
        } catch {
            throw ClipboardStoreError.sqlite("cannot read file: \(error.localizedDescription)")
        }
    }

    func isBoardLocked(_ id: Int64) throws -> Bool {
        try database.query("SELECT is_locked FROM boards WHERE id = ?", [.integer(id)]).first?.first?.int64 == 1
    }

    /// Before a locked board is deleted: its clips go back to the history unless another locked
    /// board still holds them.
    func releaseVaultItems(ofBoard id: Int64) throws {
        guard vaultKey != nil else { throw ClipboardStoreError.vaultLocked }
        let items = try storedItems(inBoard: id)
        try database.execute("DELETE FROM board_items WHERE board_id = ?", [.integer(id)])
        for item in items {
            try releaseFromVaultIfUnheld(itemID: item.id)
        }
    }

    // MARK: - Moving clips in and out of the vault

    func sealedText(_ text: String) throws -> String {
        guard let vaultKey else { throw ClipboardStoreError.vaultLocked }
        return try VaultCrypto.seal(Data(text.utf8), with: vaultKey).base64EncodedString()
    }

    /// The text behind `sealedText`; nil when it is not something this vault sealed.
    private func openedText(_ text: String) throws -> String? {
        guard let vaultKey else { throw ClipboardStoreError.vaultLocked }
        guard let sealed = Data(base64Encoded: text), let data = try? VaultCrypto.open(sealed, with: vaultKey)
        else { return nil }
        return String(decoding: data, as: UTF8.self)
    }

    /// Titles and recognised text of vault clips were stored in the clear before 1.1.1, and a link
    /// title could be: what the vault did not seal is the text itself.
    private func openedOrPlain(_ text: String) throws -> String {
        try openedText(text) ?? text
    }

    private static let sealedBlobPrefix = "v-"

    /// Writes an encrypted copy of a plain file under a name that reveals nothing, and queues the
    /// plain one for removal.
    private func sealedBlob(_ name: String?) throws -> String? {
        guard let vaultKey else { throw ClipboardStoreError.vaultLocked }
        guard let name else { return nil }
        let vaultName = Self.sealedBlobPrefix + VaultCrypto.keyedHash(name, with: vaultKey)
        if let data = try storedBlob(name) {
            try writeBlob(try VaultCrypto.seal(data, with: vaultKey), named: vaultName)
        }
        try queueBlobRemoval([name])
        return vaultName
    }

    /// Encrypts a plain clip in place and removes it from unlocked boards. Runs inside a
    /// `vaultChange`. Returns the clip's id in the vault: another one when the vault already holds
    /// the same content, which then takes over this clip's place on locked boards.
    @discardableResult
    func encrypt(_ item: ClipItem) throws -> Int64 {
        guard let vaultKey else { throw ClipboardStoreError.vaultLocked }
        guard let plainHash = try database.query("SELECT content_hash FROM items WHERE id = ?", [.integer(item.id)])
            .first?.first?.string
        else { return item.id }
        try database.execute(
            "DELETE FROM board_items WHERE item_id = ? AND board_id IN (SELECT id FROM boards WHERE is_locked = 0)",
            [.integer(item.id)])

        let vaultHash = "v:" + VaultCrypto.keyedHash(plainHash, with: vaultKey)
        if let twinID = try database.query("SELECT id FROM items WHERE content_hash = ?", [.text(vaultHash)])
            .first?.first?.int64 {
            if let title = item.title {
                try database.execute(
                    "UPDATE items SET title = COALESCE(title, ?) WHERE id = ?",
                    [.text(try sealedText(title)), .integer(twinID)])
            }
            try movePins(from: item.id, to: twinID)
            try queueBlobRemoval(item.blobNames)
            return twinID
        }

        try database.execute(
            """
            UPDATE items SET is_encrypted = 1, text = ?, link_title = ?, title = ?, ocr_text = ?, content_hash = ?,
                             blob_name = ?, rtf_blob = ?, html_blob = ?, link_image_blob = ?
            WHERE id = ?
            """,
            [
                .text(try sealedText(item.text)),
                Self.optional(try item.linkTitle.map(sealedText)),
                Self.optional(try item.title.map(sealedText)),
                Self.optional(try item.recognizedText.map(sealedText)),
                .text(vaultHash),
                Self.optional(try sealedBlob(item.blobName)),
                Self.optional(try sealedBlob(item.rtfBlobName)),
                Self.optional(try sealedBlob(item.htmlBlobName)),
                Self.optional(try sealedBlob(item.linkImageBlobName)),
                .integer(item.id),
            ])
        return item.id
    }

    /// Deletes the first clip's row, its boards going to the second.
    private func movePins(from itemID: Int64, to otherID: Int64) throws {
        try database.execute(
            """
            INSERT OR IGNORE INTO board_items (board_id, item_id, pinned_at)
            SELECT board_id, ?, pinned_at FROM board_items WHERE item_id = ?
            """,
            [.integer(otherID), .integer(itemID)])
        try database.execute("DELETE FROM board_items WHERE item_id = ?", [.integer(itemID)])
        try database.execute("DELETE FROM items WHERE id = ?", [.integer(itemID)])
    }

    /// Versions before 1.1.1 left the title and the text read from a picture in the clear, and a
    /// preview that came late wrote its title and picture in the clear. Seals them, which needs
    /// the key and so waits for an unlock.
    private func sealWhatOlderVersionsLeft() throws {
        var changed = false
        try vaultChange {
            let rows = try database.query("SELECT \(Self.columns) FROM items WHERE is_encrypted = 1")
            for item in rows.compactMap(Self.makeItem) {
                func resealed(_ text: String?) throws -> String? {
                    guard let text, try openedText(text) == nil else { return text }
                    return try sealedText(text)
                }
                let linkTitle = try resealed(item.linkTitle)
                let title = try resealed(item.title)
                let recognized = try resealed(item.recognizedText)
                var linkImage = item.linkImageBlobName
                if let name = linkImage, !name.hasPrefix(Self.sealedBlobPrefix) {
                    linkImage = try sealedBlob(name)
                }
                guard linkTitle != item.linkTitle || title != item.title
                    || recognized != item.recognizedText || linkImage != item.linkImageBlobName
                else { continue }
                changed = true
                try database.execute(
                    "UPDATE items SET link_title = ?, title = ?, ocr_text = ?, link_image_blob = ? WHERE id = ?",
                    [
                        Self.optional(linkTitle), Self.optional(title), Self.optional(recognized),
                        Self.optional(linkImage), .integer(item.id),
                    ])
            }
        }
        if changed { compact() }
    }

    /// A vault clip with its texts decrypted. File names stay the encrypted ones; the blob readers
    /// decrypt on access.
    func decrypted(_ item: ClipItem) throws -> ClipItem {
        guard item.isEncrypted else { return item }
        guard let text = try openedText(item.text) else { throw ClipboardStoreError.unreadableClip }
        return ClipItem(
            id: item.id, kind: item.kind, text: text, blobName: item.blobName,
            rtfBlobName: item.rtfBlobName, htmlBlobName: item.htmlBlobName,
            linkTitle: try item.linkTitle.map(openedOrPlain), linkImageBlobName: item.linkImageBlobName,
            linkCheckedAt: item.linkCheckedAt, isEncrypted: true, source: item.source,
            createdAt: item.createdAt, lastUsedAt: item.lastUsedAt, byteSize: item.byteSize,
            title: try item.title.map(openedOrPlain), recognizedText: try item.recognizedText.map(openedOrPlain))
    }

    /// Returns a vault clip to the plain history once no locked board holds it any more.
    /// If the history already has the same content, the two become one clip. Runs inside a
    /// `vaultChange`; a clip or file that cannot be decrypted is an error, and stays as it is.
    func releaseFromVaultIfUnheld(itemID: Int64) throws {
        guard let stored = try storedItem(id: itemID), stored.isEncrypted else { return }
        let stillHeld = try !database.query(
            """
            SELECT 1 FROM board_items JOIN boards ON boards.id = board_items.board_id
            WHERE board_items.item_id = ? AND boards.is_locked = 1 LIMIT 1
            """,
            [.integer(itemID)]).isEmpty
        guard !stillHeld else { return }
        guard let vaultKey else { throw ClipboardStoreError.vaultLocked }

        let plain = try decrypted(stored)
        func opened(_ name: String?) throws -> Data? {
            guard let name, let data = try storedBlob(name) else { return nil }
            // A preview picture an older version wrote in the clear.
            guard name.hasPrefix(Self.sealedBlobPrefix) else { return data }
            guard let plain = try? VaultCrypto.open(data, with: vaultKey) else {
                throw ClipboardStoreError.unreadableClip
            }
            return plain
        }
        let image = try opened(stored.blobName)
        let rtf = try opened(stored.rtfBlobName)
        let html = try opened(stored.htmlBlobName)
        let linkImage = try opened(stored.linkImageBlobName)

        let payload = stored.kind == .image ? (image ?? Data()) : Data(plain.text.utf8)
        let plainHash = Self.hash(kind: stored.kind, payload: payload)

        if let twinID = try database.query(
            "SELECT id FROM items WHERE content_hash = ? AND id != ?", [.text(plainHash), .integer(itemID)])
            .first?.first?.int64 {
            // The same content was copied again meanwhile: keep that clip and move the pins to it.
            try database.execute(
                "UPDATE items SET title = COALESCE(title, ?) WHERE id = ?",
                [Self.optional(plain.title), .integer(twinID)])
            try movePins(from: itemID, to: twinID)
            try queueBlobRemoval(stored.blobNames)
            return
        }

        /// Writes a decrypted file under its ordinary name; nil when the clip has no such file.
        func restored(_ data: Data?, suffix: String) throws -> String? {
            guard let data else { return nil }
            let name = plainHash + suffix
            try writeBlob(data, named: name)
            return name
        }
        try database.execute(
            """
            UPDATE items SET is_encrypted = 0, text = ?, link_title = ?, title = ?, ocr_text = ?, content_hash = ?,
                             blob_name = ?, rtf_blob = ?, html_blob = ?, link_image_blob = ?
            WHERE id = ?
            """,
            [
                .text(plain.text), Self.optional(plain.linkTitle), Self.optional(plain.title),
                Self.optional(plain.recognizedText), .text(plainHash),
                Self.optional(try restored(image, suffix: image.map { ".\(ClipImageData.fileExtension(of: $0))" } ?? ".png")),
                Self.optional(try restored(rtf, suffix: ".rtf")),
                Self.optional(try restored(html, suffix: ".html")),
                Self.optional(try restored(linkImage, suffix: ".preview")),
                .integer(itemID),
            ])
        try queueBlobRemoval(stored.blobNames)
    }
}
