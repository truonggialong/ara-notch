import AgentCore
import Foundation
import Testing
@testable import AgentFeature

@Suite @MainActor struct ClaudeHooksTests {
    /// A Claude Code settings file with this app's hooks and status line in it, and a setting
    /// of the user's own.
    private func settingsFile() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("claude-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let helper = "/Users/someone/Library/Application Support/AraNotch/bin/aranotch-hook"
        var settings: [String: Any] = ["theme": "dark"]
        settings = ClaudeHooksInstaller.install(into: settings, command: ClaudeHooksInstaller.command(forHelperAt: helper))
        settings = try #require(ClaudeStatusLineInstaller.install(
            into: settings, command: ClaudeStatusLineInstaller.command(forHelperAt: helper)))
        let file = folder.appendingPathComponent("settings.json")
        try JSONSerialization.data(withJSONObject: settings).write(to: file)
        return file
    }

    private func read(_ file: URL) throws -> [String: Any] {
        try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any])
    }

    @Test func removingAraNotchTakesOutTheHooksAndTheStatusLineAtOnce() throws {
        let file = try settingsFile()
        defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
        try ClaudeHooks(settingsFile: file).uninstallAll()
        let settings = try read(file)
        #expect(!ClaudeHooksInstaller.isInstalled(in: settings))
        #expect(ClaudeStatusLineInstaller.state(of: settings) == .absent)
        #expect(settings["theme"] as? String == "dark")
    }

    @Test func twoChangesInTheSameSecondEachKeepABackup() throws {
        // The backups were named to the second: the second change in a second failed.
        let file = try settingsFile()
        defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
        let hooks = ClaudeHooks(settingsFile: file)
        try hooks.uninstall()
        try hooks.uninstallStatusLine()
        let backups = try FileManager.default.contentsOfDirectory(atPath: file.deletingLastPathComponent().path)
            .filter { $0.hasPrefix("settings.json.aranotch-backup-") }
        #expect(backups.count == 2)
        #expect(ClaudeStatusLineInstaller.state(of: try read(file)) == .absent)
    }

    private func permissions(_ file: URL) throws -> Int {
        try #require(try FileManager.default.attributesOfItem(atPath: file.path)[.posixPermissions] as? Int)
    }

    /// Settings kept in a folder of dotfiles were replaced by a plain file, readable by others.
    @Test func settingsThatAreALinkStayALinkAndPrivate() throws {
        let real = try settingsFile()
        let folder = real.deletingLastPathComponent()
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: real.path)
        let home = folder.appendingPathComponent("home")
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        let link = home.appendingPathComponent("settings.json")
        try FileManager.default.createSymbolicLink(atPath: link.path, withDestinationPath: "../settings.json")

        let backup = try #require(try ClaudeHooks(settingsFile: link).uninstallAll())
        #expect(try FileManager.default.destinationOfSymbolicLink(atPath: link.path) == "../settings.json")
        #expect(!ClaudeHooksInstaller.isInstalled(in: try read(real)))
        #expect(try permissions(real) == 0o600)
        // The backup is a copy, not another link to the file that was just changed.
        #expect(ClaudeHooksInstaller.isInstalled(in: try read(backup)))
        #expect(try permissions(backup) == 0o600)
    }

    @Test func onlyTheFirstAndTheNewestBackupsAreKept() throws {
        let file = try settingsFile()
        let folder = file.deletingLastPathComponent()
        defer { try? FileManager.default.removeItem(at: folder) }
        let old = (1...9).map { "settings.json.aranotch-backup-2026010\($0)-120000" }
        let others = ["settings.json.backup", "settings.json.aranotch-backup-mine"]
        for name in old + others { try Data("{}".utf8).write(to: folder.appendingPathComponent(name)) }
        try ClaudeHooks(settingsFile: file).uninstall()
        let left = Set(try FileManager.default.contentsOfDirectory(atPath: folder.path))
        #expect(left.isSuperset(of: others))
        #expect(left.contains(old[0]))
        #expect(!left.contains(old[1]))
        #expect(left.isSuperset(of: old.suffix(ClaudeHooks.newestBackupsKept - 1)))
        #expect(left.filter { $0.contains("aranotch-backup-2") }.count == ClaudeHooks.newestBackupsKept + 1)
    }
}

@Suite struct ClaudeCodeUsageProbeTests {
    /// Writing to a program that has ended stopped the whole app; here it would stop the tests.
    @Test func writingToAProgramThatHasEndedDoesNotStopTheApp() throws {
        let pipe = Pipe()
        try pipe.fileHandleForReading.close()
        ClaudeCodeUsageProbe.send(Data("xin chào\n".utf8), to: pipe.fileHandleForWriting)
    }
}
