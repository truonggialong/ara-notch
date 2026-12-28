import AppKit
import Quartz

/// Shows files in the system's Quick Look panel, the one the space bar opens in Finder.
@MainActor
public final class AraQuickLook: NSObject, QLPreviewPanelDataSource, QLPreviewPanelDelegate {
    public static let shared = AraQuickLook()

    private var urls: [URL] = []
    private var closing: NSObjectProtocol?

    /// Files written only to be shown: the text of a clip has no file of its own. They hold what
    /// the user copied, so they go when the panel closes, and any left by a crash go at launch.
    public nonisolated static let temporaryFolder = FileManager.default.temporaryDirectory
        .appendingPathComponent("AraNotch-preview", isDirectory: true)

    /// Writes a file to be shown, in place of any written before. Nil when it cannot be written.
    public nonisolated static func temporaryFile(named name: String, holding data: Data) -> URL? {
        removeTemporaryFiles()
        let file = temporaryFolder.appendingPathComponent(name)
        do {
            try FileManager.default.createDirectory(
                at: temporaryFolder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
            try data.write(to: file)
            return file
        } catch {
            return nil
        }
    }

    public nonisolated static func removeTemporaryFiles() {
        try? FileManager.default.removeItem(at: temporaryFolder)
    }

    public var isShowing: Bool {
        QLPreviewPanel.sharedPreviewPanelExists() && QLPreviewPanel.shared().isVisible
    }

    /// Opens the panel on these files, or swaps what an open panel shows.
    public func show(_ urls: [URL]) {
        let existing = urls.filter { FileManager.default.fileExists(atPath: $0.path) }
        guard !existing.isEmpty, let panel = QLPreviewPanel.shared() else {
            NSSound.beep()
            return
        }
        self.urls = existing
        if closing == nil {
            closing = NotificationCenter.default.addObserver(
                forName: NSWindow.willCloseNotification, object: panel, queue: .main
            ) { _ in AraQuickLook.removeTemporaryFiles() }
        }
        panel.dataSource = self
        panel.delegate = self
        panel.reloadData()
        panel.currentPreviewItemIndex = 0
        if !panel.isVisible {
            // The app runs without a Dock icon; it has to come forward for the panel to show.
            NSApp.activate(ignoringOtherApps: true)
            panel.makeKeyAndOrderFront(nil)
        }
    }

    /// Opens the panel, or closes it when it is already showing: what the space bar does.
    public func toggle(_ urls: [URL]) {
        if isShowing {
            close()
        } else {
            show(urls)
        }
    }

    public func close() {
        guard isShowing else { return }
        QLPreviewPanel.shared().orderOut(nil)
        Self.removeTemporaryFiles()
    }

    public nonisolated func numberOfPreviewItems(in panel: QLPreviewPanel!) -> Int {
        MainActor.assumeIsolated { urls.count }
    }

    public nonisolated func previewPanel(_ panel: QLPreviewPanel!, previewItemAt index: Int) -> QLPreviewItem! {
        let url: URL? = MainActor.assumeIsolated { urls.indices.contains(index) ? urls[index] : nil }
        return url.map { $0 as NSURL }
    }
}
