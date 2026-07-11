import AppKit
import Foundation

/// NSStatusItem: bolt/mic icon, menu with dictation on/off toggle,
/// "warming up…" state, History…, Settings…, Quit.
@MainActor
public final class MenuBarController {
    public var onOpenSettings: (() -> Void)?
    public var onOpenHistory: (() -> Void)?
    public var onQuit: (() -> Void)?

    private let settings: SettingsStore

    public init(settings: SettingsStore) {
        self.settings = settings
        fatalError("unimplemented stub")
    }

    /// Reflect engine readiness in the menu (model warm-up progress).
    public func setEngineReady(_ ready: Bool) {
        fatalError("unimplemented stub")
    }

    /// Reflect current state in the icon (idle/recording/processing).
    public func setState(_ state: VeloxState) {
        fatalError("unimplemented stub")
    }
}
