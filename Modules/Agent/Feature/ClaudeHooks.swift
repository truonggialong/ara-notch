import AgentCore
import Foundation

/// Installs this app's hooks into Claude Code's settings file and removes them again.
/// The settings file is backed up before every change and written atomically.
@MainActor
final class ClaudeHooks {
    enum Problem: Error, Equatable {
        /// The settings file exists but is not a JSON object; it is left untouched.
        case unreadableSettings
        /// The helper program is missing from the app.
        case helperMissing
        /// The user already has a status line of their own.
        case foreignStatusLine
        case cannotWrite(String)
    }

    let settingsFile: URL
    /// Where the helper is copied to, so the hook keeps working when the app moves or is rebuilt.
    let helperDestination: URL
    private let bundledHelper: URL

    init(settingsFile: URL? = nil) {
        let home = FileManager.default.homeDirectoryForCurrentUser
        self.settingsFile = settingsFile ?? home.appendingPathComponent(".claude/settings.json")
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? home.appendingPathComponent("Library/Application Support")
        helperDestination = support.appendingPathComponent("AraNotch/bin/aranotch-hook")
        bundledHelper = Bundle.main.bundleURL.appendingPathComponent("Contents/MacOS/aranotch-hook")
    }

    var isInstalled: Bool {
        (try? readSettings()).map(ClaudeHooksInstaller.isInstalled(in:)) ?? false
    }

    /// Copies the helper into place, backs the settings up and adds the hooks.
    /// - Returns: the backup that was made, or nil when there was no settings file yet.
    @discardableResult
    func install() throws -> URL? {
        try copyHelper()
        let settings = try readSettings()
        let command = ClaudeHooksInstaller.command(forHelperAt: helperDestination.path)
        return try write(ClaudeHooksInstaller.install(into: settings, command: command))
    }

    /// Backs the settings up and takes the hooks out. The helper copy is left in place: a
    /// session started earlier may still call it.
    @discardableResult
    func uninstall() throws -> URL? {
        let settings = try readSettings()
        guard ClaudeHooksInstaller.isInstalled(in: settings) else { return nil }
        return try write(ClaudeHooksInstaller.uninstall(from: settings))
    }

    /// Takes out the hooks and the status line together, in one change with one backup.
    @discardableResult
    func uninstallAll() throws -> URL? {
        var settings = try readSettings()
        let hadHooks = ClaudeHooksInstaller.isInstalled(in: settings)
        let hadStatusLine = ClaudeStatusLineInstaller.state(of: settings) == .installed
        guard hadHooks || hadStatusLine else { return nil }
        if hadHooks {
            settings = ClaudeHooksInstaller.uninstall(from: settings)
        }
        if hadStatusLine {
            settings = ClaudeStatusLineInstaller.uninstall(from: settings)
        }
        return try write(settings)
    }

    /// Refreshes the helper copy when the app carries a different one (after an update).
    func refreshHelperIfInstalled() {
        guard isInstalled || statusLineState == .installed else { return }
        try? copyHelper()
    }

    // MARK: - Status line

    var statusLineState: ClaudeStatusLineInstaller.State {
        (try? readSettings()).map(ClaudeStatusLineInstaller.state(of:)) ?? .absent
    }

    /// Copies the helper into place, backs the settings up and sets the status line command.
    /// - Returns: the backup that was made; throws `.foreignStatusLine` when the user has a
    ///   status line of their own, which is never replaced.
    @discardableResult
    func installStatusLine() throws -> URL? {
        try copyHelper()
        let settings = try readSettings()
        let command = ClaudeStatusLineInstaller.command(forHelperAt: helperDestination.path)
        guard let changed = ClaudeStatusLineInstaller.install(into: settings, command: command) else {
            throw Problem.foreignStatusLine
        }
        return try write(changed)
    }

    @discardableResult
    func uninstallStatusLine() throws -> URL? {
        let settings = try readSettings()
        guard ClaudeStatusLineInstaller.state(of: settings) == .installed else { return nil }
        return try write(ClaudeStatusLineInstaller.uninstall(from: settings))
    }

    private func readSettings() throws -> [String: Any] {
        guard FileManager.default.fileExists(atPath: settingsFile.path) else { return [:] }
        guard let data = try? Data(contentsOf: settingsFile),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else { throw Problem.unreadableSettings }
        return object
    }

    /// The file itself, when the settings are a link to one kept elsewhere (a folder of dotfiles).
    /// Writing to the link would put a plain file in its place and leave the real one behind.
    private var realSettingsFile: URL {
        var file = settingsFile
        // A link to a link is followed too; a ring of them is not followed for ever.
        for _ in 0..<16 {
            guard let target = try? FileManager.default.destinationOfSymbolicLink(atPath: file.path) else { break }
            file = URL(fileURLWithPath: target, relativeTo: file.deletingLastPathComponent()).absoluteURL
        }
        return file
    }

    private func write(_ settings: [String: Any]) throws -> URL? {
        let manager = FileManager.default
        let file = realSettingsFile
        var backup: URL?
        do {
            // Only the user reads a new file; one there already keeps the permissions it has.
            var permissions = 0o600
            if manager.fileExists(atPath: file.path) {
                permissions = try manager.attributesOfItem(atPath: file.path)[.posixPermissions] as? Int ?? permissions
                backup = try backUp(file)
            } else {
                try manager.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            }
            let data = try JSONSerialization.data(
                withJSONObject: settings, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
            // Written beside the file and moved over it, so nobody finds half of it.
            let staged = file.deletingLastPathComponent().appendingPathComponent(".\(file.lastPathComponent).aranotch-new")
            try? manager.removeItem(at: staged)
            guard manager.createFile(atPath: staged.path, contents: data, attributes: [.posixPermissions: permissions]) else {
                throw CocoaError(.fileWriteUnknown)
            }
            guard rename(staged.path, file.path) == 0 else {
                let reason = String(cString: strerror(errno))
                try? manager.removeItem(at: staged)
                throw Problem.cannotWrite(reason)
            }
        } catch let problem as Problem {
            throw problem
        } catch {
            throw Problem.cannotWrite(error.localizedDescription)
        }
        removeOldBackups()
        return backup
    }

    // MARK: - Backups

    private static let backupPrefix = "settings.json.aranotch-backup-"
    /// How many of the newest backups are kept, besides the very first.
    static let newestBackupsKept = 5

    /// Copies the settings beside the settings file (beside the link, when it is one).
    private func backUp(_ file: URL) throws -> URL {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        // Named to the second, and numbered when a second change comes in the same second.
        let folder = settingsFile.deletingLastPathComponent()
        let base = Self.backupPrefix + formatter.string(from: Date())
        var copy = folder.appendingPathComponent(base)
        var number = 2
        while FileManager.default.fileExists(atPath: copy.path) {
            copy = folder.appendingPathComponent("\(base)-\(number)")
            number += 1
        }
        try FileManager.default.copyItem(at: file, to: copy)
        return copy
    }

    /// Keeps the first backup, which holds the settings as they were before AraNotch, and the
    /// newest few. Only files named exactly as this app names them are touched.
    private func removeOldBackups() {
        let folder = settingsFile.deletingLastPathComponent()
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        let backups = names.compactMap { name -> (name: String, time: String, number: Int)? in
            guard let match = name.wholeMatch(of: /settings\.json\.aranotch-backup-(\d{8}-\d{6})(?:-(\d+))?/) else { return nil }
            return (name, String(match.1), match.2.flatMap { Int($0) } ?? 1)
        }.sorted { ($0.time, $0.number) < ($1.time, $1.number) }
        for old in backups.dropFirst().dropLast(Self.newestBackupsKept) {
            try? FileManager.default.removeItem(at: folder.appendingPathComponent(old.name))
        }
    }

    private func copyHelper() throws {
        let manager = FileManager.default
        guard manager.fileExists(atPath: bundledHelper.path) else { throw Problem.helperMissing }
        if manager.contentsEqual(atPath: bundledHelper.path, andPath: helperDestination.path) { return }
        do {
            try manager.createDirectory(at: helperDestination.deletingLastPathComponent(), withIntermediateDirectories: true)
            // Copy beside the target, then swap, so a running agent never finds half a file.
            let staged = helperDestination.deletingLastPathComponent().appendingPathComponent(".aranotch-hook.new")
            try? manager.removeItem(at: staged)
            try manager.copyItem(at: bundledHelper, to: staged)
            _ = try manager.replaceItemAt(helperDestination, withItemAt: staged)
        } catch {
            throw Problem.cannotWrite(error.localizedDescription)
        }
    }
}
