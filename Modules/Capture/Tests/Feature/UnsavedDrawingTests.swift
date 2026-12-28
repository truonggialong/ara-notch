import AppKit
import CaptureCore
import Testing
@testable import CaptureFeature

/// Closing the window of a picture that was drawn on.
@MainActor
@Suite struct UnsavedDrawingTests {
    private func makeModel() throws -> CaptureEditorModel {
        let context = try #require(CGContext(
            data: nil, width: 40, height: 40, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        return CaptureEditorModel(image: try #require(context.makeImage()), displayScale: 1)
    }

    @Test func aPictureNotDrawnOnClosesWithoutAQuestion() throws {
        #expect(CaptureController.guardian(of: try makeModel()).windowShouldClose(NSWindow()))
    }

    @Test func aDrawingIsUnsavedUntilItIsTakenBack() throws {
        let model = try makeModel()
        model.tool = .rectangle
        model.drag(to: CGPoint(x: 5, y: 5))
        model.drag(to: CGPoint(x: 30, y: 30))
        model.endDrag()
        #expect(model.hasUnsavedDrawing)
        model.document.undo()
        #expect(!model.hasUnsavedDrawing)
    }
}
