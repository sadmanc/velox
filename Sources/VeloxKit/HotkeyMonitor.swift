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

    public init(trigger: TriggerKey) {
        self.trigger = trigger
    }

    /// Install the event tap. Throws HotkeyError.permissionDenied if Input
    /// Monitoring hasn't been granted, .tapCreationFailed otherwise.
    public func start() throws {
        fatalError("unimplemented stub")
    }

    public func stop() {
        fatalError("unimplemented stub")
    }

    public func setTrigger(_ trigger: TriggerKey) {
        self.trigger = trigger
    }

    /// CGPreflightListenEventAccess — true if Input Monitoring is granted.
    public static func hasPermission() -> Bool {
        fatalError("unimplemented stub")
    }

    /// CGRequestListenEventAccess — prompts/opens System Settings.
    @discardableResult
    public static func requestPermission() -> Bool {
        fatalError("unimplemented stub")
    }
}

public enum HotkeyError: Error, Sendable {
    case permissionDenied
    case tapCreationFailed
}
