import AppKit
import Foundation
import SwiftUI

/// The overlay's NSPanel. Must NEVER take focus — the user's insertion point
/// stays exactly where it is while they dictate.
final class VeloxOverlayPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// The Wisprflow-style floating pill: a non-activating NSPanel at
/// bottom-center of the active screen, hosting WaveformView.
/// MUST NEVER steal focus from the target app:
/// styleMask includes .nonactivatingPanel, level .floating (or above),
/// panel never becomes key/main, collectionBehavior joins all Spaces +
/// full-screen apps.
@MainActor
public final class OverlayController {
    private let model = WaveformModel()
    private var panel: VeloxOverlayPanel?

    /// Bumped on every show()/hide() so a stale hide completion never
    /// orders out a panel that has since been re-shown.
    private var generation = 0

    private let pillSize = NSSize(width: WaveformView.pillWidth, height: WaveformView.pillHeight)
    private let bottomOffset: CGFloat = 60
    private let showDuration: TimeInterval = 0.15
    private let hideDuration: TimeInterval = 0.20

    public init() {}

    /// Show the pill (recording look) with a quick fade/scale-in.
    public func show() {
        generation &+= 1
        let panel = ensurePanel()

        model.resetLevels()
        model.state = .recording
        model.isShown = false
        positionOnActiveScreen(panel)

        panel.alphaValue = 0
        // Ordering front WITHOUT activating: the focused app keeps focus.
        panel.orderFrontRegardless()

        NSAnimationContext.runAnimationGroup { context in
            context.duration = showDuration
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().alphaValue = 1
        }
        withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
            model.isShown = true
        }
    }

    /// Feed the live mic level (0...1) into the waveform.
    public func update(level: Float) {
        model.push(level: level)
    }

    /// Switch the pill visuals: .recording (live waveform) or
    /// .processing (indeterminate shimmer while transcribe+cleanup runs).
    public func setState(_ state: VeloxState) {
        model.state = state
    }

    /// Hide with a quick fade-out.
    public func hide() {
        guard let panel, panel.isVisible else { return }
        generation &+= 1
        let hideGeneration = generation

        withAnimation(.easeIn(duration: hideDuration)) {
            model.isShown = false
        }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = hideDuration
            context.timingFunction = CAMediaTimingFunction(name: .easeIn)
            panel.animator().alphaValue = 0
        }

        // Order out only after the fade finishes, and only if no show()
        // happened in between.
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: UInt64((self?.hideDuration ?? 0.2) * 1_000_000_000) + 30_000_000)
            guard let self, self.generation == hideGeneration else { return }
            self.panel?.orderOut(nil)
            self.model.state = .idle
            self.model.resetLevels()
        }
    }

    // MARK: - Panel setup

    private func ensurePanel() -> VeloxOverlayPanel {
        if let panel { return panel }

        let newPanel = VeloxOverlayPanel(
            contentRect: NSRect(origin: .zero, size: pillSize),
            styleMask: [.nonactivatingPanel, .borderless, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        newPanel.level = .statusBar
        newPanel.isOpaque = false
        newPanel.backgroundColor = .clear
        newPanel.hasShadow = true
        newPanel.ignoresMouseEvents = true
        newPanel.hidesOnDeactivate = false
        newPanel.isReleasedWhenClosed = false
        newPanel.isMovable = false
        newPanel.animationBehavior = .none
        newPanel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]

        let hostingView = NSHostingView(rootView: WaveformView(model: model))
        hostingView.frame = NSRect(origin: .zero, size: pillSize)
        hostingView.autoresizingMask = [.width, .height]
        newPanel.contentView = hostingView

        panel = newPanel
        return newPanel
    }

    /// Horizontally centered, `bottomOffset` above the bottom edge of the
    /// screen the user is working on. NSScreen.main tracks OUR key window
    /// (usually none — accessory app), so use the screen under the mouse.
    private func positionOnActiveScreen(_ panel: NSPanel) {
        let mouse = NSEvent.mouseLocation
        let active = NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) }
        guard let screen = active ?? NSScreen.main ?? NSScreen.screens.first else { return }
        let screenFrame = screen.frame
        let origin = NSPoint(
            x: screenFrame.midX - pillSize.width / 2,
            y: screenFrame.minY + bottomOffset
        )
        panel.setFrame(NSRect(origin: origin, size: pillSize), display: true)
    }
}
