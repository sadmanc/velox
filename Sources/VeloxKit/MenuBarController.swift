import AppKit
import Combine
import Foundation

/// NSStatusItem: bolt/mic icon, menu with dictation on/off toggle,
/// "warming up…" state, History…, Settings…, Quit.
@MainActor
public final class MenuBarController: NSObject {
    public var onOpenDashboard: (() -> Void)?
    public var onOpenSettings: (() -> Void)?
    public var onOpenHistory: (() -> Void)?
    public var onQuit: (() -> Void)?

    private let settings: SettingsStore
    private let statusItem: NSStatusItem

    private let dashboardItem = NSMenuItem(title: "Open Velox", action: nil, keyEquivalent: "o")
    private let toggleItem = NSMenuItem(title: "Dictation: On", action: nil, keyEquivalent: "")
    private let warmingUpItem = NSMenuItem(title: "Warming up…", action: nil, keyEquivalent: "")
    private let historyItem = NSMenuItem(title: "History…", action: nil, keyEquivalent: "")
    private let settingsItem = NSMenuItem(title: "Settings…", action: nil, keyEquivalent: ",")
    private let quitItem = NSMenuItem(title: "Quit Velox", action: nil, keyEquivalent: "q")

    private var currentState: VeloxState = .idle
    private var engineReady = false
    private var cancellables = Set<AnyCancellable>()

    public init(settings: SettingsStore) {
        self.settings = settings
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        super.init()

        warmingUpItem.isEnabled = false

        dashboardItem.target = self
        dashboardItem.action = #selector(openDashboard)
        toggleItem.target = self
        toggleItem.action = #selector(toggleDictation)
        historyItem.target = self
        historyItem.action = #selector(openHistory)
        settingsItem.target = self
        settingsItem.action = #selector(openSettings)
        quitItem.target = self
        quitItem.action = #selector(quit)

        let menu = NSMenu()
        menu.addItem(dashboardItem)
        menu.addItem(toggleItem)
        menu.addItem(.separator())
        menu.addItem(warmingUpItem)
        menu.addItem(historyItem)
        menu.addItem(settingsItem)
        menu.addItem(.separator())
        menu.addItem(quitItem)
        statusItem.menu = menu

        statusItem.button?.toolTip = "Velox"

        updateToggleItem()
        updateWarmingUpVisibility()
        updateIcon()
        observeSettings()
    }

    /// Reflect engine readiness in the menu (model warm-up progress).
    public func setEngineReady(_ ready: Bool) {
        engineReady = ready
        updateWarmingUpVisibility()
    }

    /// Reflect current state in the icon (idle/recording/processing).
    public func setState(_ state: VeloxState) {
        currentState = state
        updateIcon()
    }

    // MARK: - Actions

    @objc private func openDashboard() {
        onOpenDashboard?()
    }

    @objc private func toggleDictation() {
        settings.dictationEnabled.toggle()
    }

    @objc private func openHistory() {
        onOpenHistory?()
    }

    @objc private func openSettings() {
        onOpenSettings?()
    }

    @objc private func quit() {
        onQuit?()
    }

    // MARK: - State

    private func observeSettings() {
        settings.$dictationEnabled
            .sink { [weak self] _ in
                guard let self else { return }
                self.updateToggleItem()
                self.updateIcon()
            }
            .store(in: &cancellables)
    }

    private func updateToggleItem() {
        toggleItem.title = settings.dictationEnabled ? "Dictation: On" : "Dictation: Off"
        toggleItem.state = settings.dictationEnabled ? .on : .off
    }

    private func updateWarmingUpVisibility() {
        warmingUpItem.isHidden = engineReady
    }

    private func updateIcon() {
        let symbolName: String
        if !settings.dictationEnabled {
            symbolName = "bolt.slash.fill"
        } else {
            switch currentState {
            case .idle:
                symbolName = "bolt.fill"
            case .recording:
                symbolName = "waveform"
            case .processing:
                symbolName = "arrow.triangle.2.circlepath"
            }
        }

        let image = NSImage(systemSymbolName: symbolName, accessibilityDescription: "Velox")
        image?.isTemplate = true
        statusItem.button?.image = image
        // Dim the icon when dictation is turned off, on top of the slash glyph.
        statusItem.button?.alphaValue = settings.dictationEnabled ? 1.0 : 0.5
    }
}
