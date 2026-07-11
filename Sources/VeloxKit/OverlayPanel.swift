import AppKit
import Foundation
import SwiftUI

/// The Wisprflow-style floating pill: a non-activating NSPanel at
/// bottom-center of the active screen, hosting WaveformView.
/// MUST NEVER steal focus from the target app:
/// styleMask includes .nonactivatingPanel, level .floating (or above),
/// panel never becomes key/main, collectionBehavior joins all Spaces +
/// full-screen apps.
@MainActor
public final class OverlayController {
    public init() {}

    /// Show the pill (recording look) with a quick fade/scale-in.
    public func show() {
        fatalError("unimplemented stub")
    }

    /// Feed the live mic level (0...1) into the waveform.
    public func update(level: Float) {
        fatalError("unimplemented stub")
    }

    /// Switch the pill visuals: .recording (live waveform) or
    /// .processing (indeterminate shimmer while transcribe+cleanup runs).
    public func setState(_ state: VeloxState) {
        fatalError("unimplemented stub")
    }

    /// Hide with a quick fade-out.
    public func hide() {
        fatalError("unimplemented stub")
    }
}
