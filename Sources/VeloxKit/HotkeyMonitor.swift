import CoreGraphics
import Foundation

/// Global trigger-key monitor. CGEventTap on .flagsChanged, listen-only.
/// fn = .maskSecondaryFn. Needs Input Monitoring permission.
/// Must health-check the tap (CGEvent.tapIsEnabled) — taps can silently die
/// after re-signing, and get disabled by timeouts.
@MainActor
public final class HotkeyMonitor {
    public var onPress: (() -> Void)?
    public var onRelease: (() -> Void)?
    public private(set) var trigger: TriggerKey

    /// Whether the trigger key is physically down right now. Lets the app
    /// recover a press that arrived while it couldn't start recording
    /// (warming up / still processing) — no new flagsChanged event will fire
    /// for a key that's already held.
    public var isHeld: Bool { isPressed }

    private var tap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var healthTimer: Timer?
    private var isPressed = false

    /// How often the health check verifies the tap is still alive.
    private static let healthCheckInterval: TimeInterval = 3.0

    public init(trigger: TriggerKey) {
        self.trigger = trigger
    }

    /// Install the event tap. Throws HotkeyError.permissionDenied if Input
    /// Monitoring hasn't been granted, .tapCreationFailed otherwise.
    public func start() throws {
        guard tap == nil else { return } // already running
        guard CGPreflightListenEventAccess() else {
            throw HotkeyError.permissionDenied
        }
        try installTap()
        startHealthTimer()
    }

    public func stop() {
        healthTimer?.invalidate()
        healthTimer = nil
        teardownTap()
        isPressed = false
    }

    /// Live-switch the trigger key. If the old trigger is mid-press, a
    /// release is synthesized so downstream state can't get stuck recording.
    public func setTrigger(_ trigger: TriggerKey) {
        guard trigger != self.trigger else { return }
        self.trigger = trigger
        if isPressed {
            isPressed = false
            onRelease?()
        }
    }

    /// CGPreflightListenEventAccess — true if Input Monitoring is granted.
    public static func hasPermission() -> Bool {
        CGPreflightListenEventAccess()
    }

    /// CGRequestListenEventAccess — prompts/opens System Settings.
    @discardableResult
    public static func requestPermission() -> Bool {
        CGRequestListenEventAccess()
    }

    // MARK: - Tap lifecycle

    private func installTap() throws {
        let mask = CGEventMask(1 << CGEventType.flagsChanged.rawValue)
        let refcon = Unmanaged.passUnretained(self).toOpaque()
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .listenOnly,
            eventsOfInterest: mask,
            callback: veloxHotkeyTapCallback,
            userInfo: refcon
        ) else {
            throw HotkeyError.tapCreationFailed
        }
        guard let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0) else {
            CFMachPortInvalidate(tap)
            throw HotkeyError.tapCreationFailed
        }
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        self.tap = tap
        self.runLoopSource = source
    }

    private func teardownTap() {
        if let source = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
            runLoopSource = nil
        }
        if let tap {
            CGEvent.tapEnable(tap: tap, enable: false)
            CFMachPortInvalidate(tap)
            self.tap = nil
        }
    }

    private func startHealthTimer() {
        healthTimer?.invalidate()
        let timer = Timer(timeInterval: Self.healthCheckInterval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.healthCheck()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        healthTimer = timer
    }

    /// Taps can be silently dead (e.g. after the binary was re-signed) with
    /// no disabled-event ever delivered. Re-enable in place; if that doesn't
    /// stick, tear down and reinstall from scratch.
    private func healthCheck() {
        guard let tap else { return }
        if CGEvent.tapIsEnabled(tap: tap) { return }
        CGEvent.tapEnable(tap: tap, enable: true)
        if CGEvent.tapIsEnabled(tap: tap) { return }
        // Still dead — full reinstall. If we were mid-press when the tap
        // died, synthesize a release so the app doesn't record forever.
        teardownTap()
        if isPressed {
            isPressed = false
            onRelease?()
        }
        do {
            try installTap()
        } catch {
            // Reinstall failed (permission revoked / transient). The timer
            // keeps firing, so we retry on the next tick.
        }
    }

    // MARK: - Event handling (called from the tap callback, on main)

    fileprivate func handleTapDisabled() {
        if let tap {
            CGEvent.tapEnable(tap: tap, enable: true)
        }
    }

    fileprivate func handleFlagsChanged(keycode: Int64, flags: CGEventFlags) {
        guard keycode == trigger.veloxKeycode else { return }
        if trigger.veloxIsActive(in: flags) {
            guard !isPressed else { return } // repeat/stray press: ignore
            isPressed = true
            onPress?()
        } else {
            guard isPressed else { return } // release without press: ignore
            isPressed = false
            onRelease?()
        }
    }
}

public enum HotkeyError: Error, Sendable {
    case permissionDenied
    case tapCreationFailed
}

// MARK: - Trigger key mapping

extension TriggerKey {
    /// Virtual keycode reported in the .flagsChanged event.
    fileprivate var veloxKeycode: Int64 {
        switch self {
        case .fn: return 63
        case .rightCommand: return 54 // left ⌘ is 55 and must NOT trigger
        }
    }

    /// Whether this trigger key is down according to the event's flags.
    fileprivate func veloxIsActive(in flags: CGEventFlags) -> Bool {
        switch self {
        case .fn:
            return flags.contains(.maskSecondaryFn)
        case .rightCommand:
            guard flags.contains(.maskCommand) else { return false }
            // Device-dependent bits distinguish left (0x08) from right (0x10)
            // ⌘ so holding left ⌘ across a right-⌘ release can't wedge us.
            let deviceBits = flags.rawValue & 0x18
            if deviceBits == 0 { return true } // driver doesn't report sides
            return (flags.rawValue & 0x10) != 0
        }
    }
}

// MARK: - C callback bridge

/// The tap's run-loop source lives on the main run loop, so this fires on the
/// main thread; assumeIsolated bridges back into the @MainActor monitor.
private func veloxHotkeyTapCallback(
    proxy: CGEventTapProxy,
    type: CGEventType,
    event: CGEvent,
    refcon: UnsafeMutableRawPointer?
) -> Unmanaged<CGEvent>? {
    guard let refcon else { return Unmanaged.passUnretained(event) }
    let monitor = Unmanaged<HotkeyMonitor>.fromOpaque(refcon).takeUnretainedValue()
    switch type {
    case .tapDisabledByTimeout, .tapDisabledByUserInput:
        MainActor.assumeIsolated {
            monitor.handleTapDisabled()
        }
    case .flagsChanged:
        // Extract Sendable scalars before hopping so the CGEvent itself
        // never crosses an isolation boundary.
        let keycode = event.getIntegerValueField(.keyboardEventKeycode)
        let flags = event.flags
        MainActor.assumeIsolated {
            monitor.handleFlagsChanged(keycode: keycode, flags: flags)
        }
    default:
        break
    }
    return Unmanaged.passUnretained(event)
}
