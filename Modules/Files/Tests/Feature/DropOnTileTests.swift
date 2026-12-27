import AppKit
import FilesCore
import Foundation
import Testing
@testable import FilesFeature

/// Files let go over an action's tile while the page already keeps others.
@MainActor
@Suite struct DropOnTileTests {
    private func withFolder(_ body: (URL) async throws -> Void) async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("aranotch-drop-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        try await body(folder)
    }

    private func picture(_ name: String, in folder: URL) throws -> URL {
        let context = try #require(CGContext(
            data: nil, width: 40, height: 40, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.fill(CGRect(x: 0, y: 0, width: 20, height: 40))
        let image = try #require(context.makeImage())
        let data = try #require(NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]))
        let url = folder.appendingPathComponent(name)
        try data.write(to: url)
        return url
    }

    @Test func onlyTheFilesLetGoOverTheTileAreChanged() async throws {
        try await withFolder { folder in
            let controller = FilesController()
            let kept = try picture("kept.png", in: folder), dropped = try picture("dropped.png", in: folder)
            controller.add([kept])
            controller.viewModel.onDropOnTile?([dropped], .resize)
            for _ in 0..<500 where controller.viewModel.isBusy { try await Task.sleep(for: .milliseconds(10)) }
            #expect(controller.viewModel.files == [kept, dropped])
            #expect(controller.viewModel.results.count == 1)
            #expect(controller.viewModel.results.first?.lastPathComponent.hasPrefix("dropped") == true)
        }
    }

    @Test func aFileTheActionCannotTakeIsKeptAndThePageSaysSo() async throws {
        try await withFolder { folder in
            let controller = FilesController()
            let kept = try picture("kept.png", in: folder)
            let text = folder.appendingPathComponent("a.txt")
            try Data("a".utf8).write(to: text)
            controller.add([kept])
            controller.viewModel.onDropOnTile?([text], .compress)
            #expect(!controller.viewModel.isBusy)
            #expect(controller.viewModel.files == [kept, text])
            #expect(controller.viewModel.message != nil)
        }
    }
}
