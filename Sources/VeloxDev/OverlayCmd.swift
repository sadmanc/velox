import AppKit
import Foundation
import VeloxKit

/// Show the overlay pill with synthetic levels for ~10s: recording state with
/// fake waveform, then processing shimmer, then hide. Must not steal focus.
/// `velox-dev overlay`
@MainActor
func runOverlayCmd(_ args: [String]) async {
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)

    let overlay = OverlayController()

    print("watch the pill at bottom-center; verify your focused window never loses focus")
    print("overlay: recording (synthetic levels) 5s -> processing shimmer 3s -> hide")

    Task { @MainActor in
        overlay.show()

        // ~30Hz synthetic mic levels: layered sine waves + noise, 5 seconds.
        let start = Date()
        while Date().timeIntervalSince(start) < 5 {
            let t = Date().timeIntervalSince(start)
            let wave = 0.45 + 0.30 * sin(t * 5.0) + 0.15 * sin(t * 13.0 + 1.7)
            let noise = Double.random(in: -0.12...0.12)
            overlay.update(level: Float(min(max(wave + noise, 0), 1)))
            try? await Task.sleep(nanoseconds: 33_000_000)
        }

        overlay.setState(.processing)
        try? await Task.sleep(nanoseconds: 3_000_000_000)

        overlay.hide()
        // Let the fade-out finish before exiting.
        try? await Task.sleep(nanoseconds: 400_000_000)
        print("overlay: done")
        exit(0)
    }

    // Spin the AppKit run loop so panel ordering + SwiftUI animations run.
    // The task above exits the process when the demo is finished.
    app.run()
}
