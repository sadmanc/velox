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

    // Pill geometry (points).
    static let pillWidth: CGFloat = 220
    static let pillHeight: CGFloat = 64
    private let barWidth: CGFloat = 2.5
    private let barSpacing: CGFloat = 2
    private let dotHeight: CGFloat = 5
    private let maxBarHeight: CGFloat = 36

    public var body: some View {
        ZStack {
            Capsule(style: .continuous)
                .fill(Color.black.opacity(0.78))
                .overlay(
                    Capsule(style: .continuous)
                        .strokeBorder(Color.white.opacity(0.09), lineWidth: 1)
                )

            Group {
                if model.state == .processing {
                    processingBars
                        .transition(.opacity)
                } else {
                    levelBars
                        .transition(.opacity)
                }
            }
            .padding(.horizontal, 20)
        }
        .frame(width: Self.pillWidth, height: Self.pillHeight)
        .animation(.easeInOut(duration: 0.25), value: model.state)
        .scaleEffect(model.isShown ? 1.0 : 0.92)
    }

    /// Recording (and idle) look: each bar tracks a slot of the level ring.
    /// The ring shifts left on every push, so the spring animation makes the
    /// waveform flow leftward like Wisprflow's.
    private var levelBars: some View {
        HStack(alignment: .center, spacing: barSpacing) {
            ForEach(0..<WaveformModel.barCount, id: \.self) { index in
                let level = CGFloat(model.levels[index])
                Capsule(style: .continuous)
                    .fill(Color.white.opacity(0.55 + 0.45 * level))
                    .frame(width: barWidth, height: barHeight(for: level))
            }
        }
        .frame(maxWidth: .infinity)
        .animation(.spring(response: 0.18, dampingFraction: 0.65), value: model.levels)
    }

    /// Processing look: bars collapse to dots and a smooth bump of height +
    /// brightness travels left-to-right, indeterminate-progress style.
    private var processingBars: some View {
        TimelineView(.animation) { context in
            let time = context.date.timeIntervalSinceReferenceDate
            HStack(alignment: .center, spacing: barSpacing) {
                ForEach(0..<WaveformModel.barCount, id: \.self) { index in
                    let bump = shimmerBump(barIndex: index, time: time)
                    Capsule(style: .continuous)
                        .fill(Color.white.opacity(0.35 + 0.6 * bump))
                        .frame(width: barWidth, height: dotHeight + 16 * bump)
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func barHeight(for level: CGFloat) -> CGFloat {
        let clamped = min(max(level, 0), 1)
        // Slight ease so quiet speech still reads as motion.
        let eased = pow(clamped, 0.85)
        return dotHeight + (maxBarHeight - dotHeight) * eased
    }

    /// Gaussian bump (0...1) sweeping across the bar row, wrapping smoothly.
    private func shimmerBump(barIndex: Int, time: TimeInterval) -> CGFloat {
        let count = CGFloat(WaveformModel.barCount)
        let pad: CGFloat = 6 // lets the bump slide fully off each edge
        let period: TimeInterval = 1.2
        let progress = CGFloat(time.truncatingRemainder(dividingBy: period) / period)
        let phase = progress * (count + 2 * pad) - pad
        let distance = CGFloat(barIndex) - phase
        let sigma: CGFloat = 3.2
        return CGFloat(exp(Double(-(distance * distance) / (2 * sigma * sigma))))
    }
}

/// Level history + state driving WaveformView. Fed from AudioRecorder.onLevel
/// (already hopped to MainActor by the caller).
@MainActor
public final class WaveformModel: ObservableObject {
    /// Number of bars in the pill (fixed-length level ring).
    public static let barCount = 40

    @Published public var state: VeloxState = .idle

    /// Most recent `barCount` levels, oldest first. Always exactly
    /// `barCount` elements; idle slots are 0 (bars rest at dot height).
    @Published public private(set) var levels: [Float]

    /// Drives the fade/scale presentation transition inside the pill.
    /// Owned by OverlayController; views only read it.
    @Published var isShown: Bool = false

    public init() {
        levels = Array(repeating: 0, count: Self.barCount)
    }

    public func push(level: Float) {
        let clamped = min(max(level, 0), 1)
        var next = levels
        next.removeFirst()
        next.append(clamped)
        levels = next
    }

    /// Reset all bars back to the resting dot state.
    func resetLevels() {
        levels = Array(repeating: 0, count: Self.barCount)
    }
}
