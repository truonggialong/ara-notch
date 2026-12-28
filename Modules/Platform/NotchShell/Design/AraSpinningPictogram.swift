import AppKit
import SwiftUI

/// A pictogram that turns for as long as it shows, such as the orbit while an agent works. The
/// system turns the picture by itself: turned by SwiftUI, every frame laid the whole notch out
/// again, on every display, which took a fifth of a processor core for hours at a time.
///
/// The sides of the closed notch are drawn as one picture (`drawingGroup`), which cannot hold a
/// view of the system's. So the side only keeps the place (`AraSpinPlace`), and what turns is laid
/// over the picture there (`araSpinsInPlace`), at the size it is shown.
struct AraSpinningPictogram: NSViewRepresentable {
    let pictogram: AraPictogram
    let color: Color
    let size: CGFloat

    func makeNSView(context: Context) -> SpinningPictureView { SpinningPictureView() }

    func updateNSView(_ view: SpinningPictureView, context: Context) {
        guard view.shown?.pictogram != pictogram || view.shown?.color != color || view.shown?.size != size else { return }
        view.shown = (pictogram, color, size)
        let renderer = ImageRenderer(content: AraPictogramView(pictogram, size: size).foregroundStyle(color))
        // Sharp at two pixels a point, turned to any angle.
        renderer.scale = 3
        view.picture = renderer.cgImage
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: SpinningPictureView, context: Context) -> CGSize? {
        CGSize(width: size, height: size)
    }
}

/// Where a pictogram is to turn.
struct AraSpinMark {
    let pictogram: AraPictogram
    let color: Color
    let bounds: Anchor<CGRect>
}

private struct AraSpinKey: PreferenceKey {
    static let defaultValue: [AraSpinMark] = []
    static func reduce(value: inout [AraSpinMark], nextValue: () -> [AraSpinMark]) { value += nextValue() }
}

/// Keeps the place of a pictogram that turns.
struct AraSpinPlace: View {
    let pictogram: AraPictogram
    let color: Color
    let size: CGFloat

    var body: some View {
        Color.clear
            .frame(width: size, height: size)
            .anchorPreference(key: AraSpinKey.self, value: .bounds) {
                [AraSpinMark(pictogram: pictogram, color: color, bounds: $0)]
            }
    }
}

extension View {
    /// Lays what turns over the places kept for it in this view.
    func araSpinsInPlace() -> some View {
        overlayPreferenceValue(AraSpinKey.self) { marks in
            GeometryReader { area in
                ForEach(marks.indices, id: \.self) { index in
                    let place = area[marks[index].bounds]
                    AraSpinningPictogram(pictogram: marks[index].pictogram, color: marks[index].color, size: place.width)
                        .frame(width: place.width, height: place.height)
                        .position(x: place.midX, y: place.midY)
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

final class SpinningPictureView: NSView {
    /// Degrees a second, as the other motions of the notices have it.
    static let speed: Double = 260
    private static let key = "spin"

    var shown: (pictogram: AraPictogram, color: Color, size: CGFloat)?
    var picture: CGImage? { didSet { turning.contents = picture } }
    let turning = CALayer()

    init() {
        super.init(frame: .zero)
        wantsLayer = true
        turning.contentsGravity = .resizeAspect
        turning.minificationFilter = .trilinear
        layer?.addSublayer(turning)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used from a nib") }

    /// The pointer goes through to the notch.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        turning.bounds = CGRect(origin: .zero, size: bounds.size)
        turning.position = CGPoint(x: bounds.midX, y: bounds.midY)
        CATransaction.commit()
    }

    /// A layer forgets its animations when it leaves the screen.
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        turning.removeAnimation(forKey: Self.key)
        guard window != nil else { return }
        let spin = CABasicAnimation(keyPath: "transform.rotation.z")
        spin.fromValue = 0
        // Clockwise, in a view whose y goes up.
        spin.toValue = -2 * Double.pi
        spin.duration = 360 / Self.speed
        spin.repeatCount = .infinity
        spin.isRemovedOnCompletion = false
        // A small mark needs no more than thirty frames a second.
        spin.preferredFrameRateRange = CAFrameRateRange(minimum: 24, maximum: 30, preferred: 30)
        turning.add(spin, forKey: Self.key)
    }
}
