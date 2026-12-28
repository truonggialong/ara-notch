import AppKit
import Testing
import UniformTypeIdentifiers
@testable import FilesFeature

@MainActor
@Suite struct FileThumbnailTests {
    @Test func aLargePictureIsShownFromASmallCopy() async throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("aranotch-tests-\(UUID().uuidString).png")
        defer { try? FileManager.default.removeItem(at: file) }
        let context = try #require(CGContext(
            data: nil, width: 2_000, height: 1_000, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
        let image = try #require(context.makeImage())
        let destination = try #require(CGImageDestinationCreateWithURL(file as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, image, nil)
        #expect(CGImageDestinationFinalize(destination))

        let thumbnails = FileThumbnails()
        thumbnails.load(file)
        for _ in 0..<100 where thumbnails.pictures[file] == nil { try await Task.sleep(for: .milliseconds(20)) }
        let picture = try #require(thumbnails.pictures[file])
        #expect(picture.size == NSSize(width: 320, height: 160))
    }
}
