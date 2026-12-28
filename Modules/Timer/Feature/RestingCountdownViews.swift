import NotchShell
import SwiftUI
import TimerCore

/// Left of the camera while a countdown runs: a ring that fills as the time runs out.
struct RestingCountdownRing: View {
    @ObservedObject var model: TimerViewModel

    var body: some View {
        AraProgressRing(fraction: model.resting?.timer.progress(at: model.now) ?? 1)
            .frame(width: 15, height: 15)
    }
}

/// Right of the camera: the time left of the countdown that ends soonest.
struct RestingCountdownTime: View {
    @ObservedObject var model: TimerViewModel

    var body: some View {
        let text = TimerFormat.clock(model.resting?.timer.remaining(at: model.now) ?? 0)
        Text(text)
            .font(.system(size: 12, weight: .semibold))
            .araRollingDigits(text)
    }
}
