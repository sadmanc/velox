import SwiftUI

/// The live waveform inside the pill: a row of vertical bars whose heights
/// follow recent mic levels (Wisprflow look — smooth, springy, white bars on
/// a dark translucent capsule). In .processing state, bars animate in an
/// indeterminate shimmer instead of tracking levels.
public struct WaveformView: View {
    @ObservedObject var model: WaveformModel

    public init(model: WaveformModel) {
        self.model = model
    }

    public var body: some View {
        Text("unimplemented stub")
    }
}

/// Level history + state driving WaveformView. Fed from AudioRecorder.onLevel
/// (already hopped to MainActor by the caller).
@MainActor
public final class WaveformModel: ObservableObject {
    @Published public var state: VeloxState = .idle

    public init() {}

    public func push(level: Float) {
        fatalError("unimplemented stub")
    }
}
