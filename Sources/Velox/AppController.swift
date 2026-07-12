import AppKit
import Combine
import Foundation
import VeloxKit

/// Wires every module into the dictation flow:
/// hotkey press → record + overlay → release → transcribe → cleanup → paste.
@MainActor
final class AppController {
    private let settings = SettingsStore()
    private let history = HistoryStore()
    private let engine = TranscriptionEngine()
    private let cleanup = AutoCleanup()
    private let recorder = AudioRecorder()
    private let overlay = OverlayController()
    private var hotkey: HotkeyMonitor
    private var menuBar: MenuBarController?

    private var state: VeloxState = .idle
    private var engineReady = false
    private var pressStart: Date?
    private var targetApp: (bundleID: String?, name: String?) = (nil, nil)
    private var cancellables = Set<AnyCancellable>()
    private var promptedForInputMonitoring = false

    /// Holds shorter than this are accidental taps — cancel silently.
    private let minHoldSeconds: TimeInterval = 0.25

    init() {
        hotkey = HotkeyMonitor(trigger: settings.trigger)
    }

    func start() {
        menuBar = MenuBarController(settings: settings)
        menuBar?.onOpenDashboard = { [weak self] in self?.showDashboard(tab: .home) }
        menuBar?.onOpenSettings = { [weak self] in self?.showDashboard(tab: .settings) }
        menuBar?.onOpenHistory = { [weak self] in self?.showDashboard(tab: .history) }
        menuBar?.onQuit = { NSApp.terminate(nil) }
        menuBar?.setEngineReady(false)

        recorder.onLevel = { [weak self] level in
            Task { @MainActor [weak self] in
                self?.overlay.update(level: level)
            }
        }

        hotkey.onPress = { [weak self] in self?.beginDictation() }
        hotkey.onRelease = { [weak self] in self?.endDictation() }

        settings.$trigger
            .dropFirst()
            .sink { [weak self] key in self?.hotkey.setTrigger(key) }
            .store(in: &cancellables)

        bootstrapPermissions()
        warmUpEngine()
        startHotkey()

        // Full-app launch experience: opening Velox shows the dashboard.
        showDashboard(tab: .home)
    }

    /// Open (or focus) the main window on the given tab. Also the Dock-icon
    /// reopen target.
    func showDashboard(tab: DashboardTab) {
        DashboardPresenter.show(tab: tab, settings: settings, history: history)
    }

    // MARK: - Startup

    private func warmUpEngine() {
        Task { [weak self] in
            guard let self else { return }
            do {
                try await self.engine.warmUp()
                self.engineReady = true
                self.menuBar?.setEngineReady(true)
                self.resumeIfStillHeld()
            } catch {
                NSLog("Velox: engine warm-up failed: \(error)")
                self.menuBar?.setEngineReady(false)
            }
        }
    }

    private func startHotkey() {
        do {
            try hotkey.start()
        } catch {
            NSLog("Velox: hotkey start failed (\(error)) — waiting for Input Monitoring grant")
            if !promptedForInputMonitoring {
                promptedForInputMonitoring = true
                HotkeyMonitor.requestPermission()
                showDashboard(tab: .settings)
            }
            // Self-heal: retry until the permission lands — no manual restart.
            Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: 3_000_000_000)
                self?.startHotkey()
            }
        }
    }

    private func bootstrapPermissions() {
        AudioRecorder.requestPermission { granted in
            if !granted { NSLog("Velox: microphone permission not granted") }
        }
        let inputOK = HotkeyMonitor.hasPermission()
        let axOK = PasteService.hasAccessibilityPermission(prompt: false)
        if !inputOK || !axOK {
            // Surface the permissions panel so the status rows guide the user.
            showDashboard(tab: .settings)
            _ = PasteService.hasAccessibilityPermission(prompt: true)
        }
    }

    // MARK: - Dictation flow

    private func beginDictation() {
        guard settings.dictationEnabled, engineReady, state == .idle else { return }
        do {
            targetApp = PasteService.frontmostApp()
            try recorder.start()
            pressStart = Date()
            state = .recording
            overlay.setState(.recording)
            overlay.show()
            menuBar?.setState(.recording)
        } catch {
            NSLog("Velox: recorder start failed: \(error)")
            state = .idle
        }
    }

    private func endDictation() {
        guard state == .recording else { return }
        let samples = recorder.stop()
        let held = pressStart.map { Date().timeIntervalSince($0) } ?? 0
        pressStart = nil

        guard held >= minHoldSeconds, !samples.isEmpty else {
            state = .idle
            overlay.hide()
            menuBar?.setState(.idle)
            return
        }

        state = .processing
        overlay.setState(.processing)
        menuBar?.setState(.processing)

        let context = CleanupContext(
            appBundleID: targetApp.bundleID,
            appName: targetApp.name,
            customVocabulary: settings.customVocabulary,
            tone: settings.tone)
        let cleanupEnabled = settings.cleanupEnabled
        let duration = Double(samples.count) / 16000.0

        Task { [weak self] in
            guard let self else { return }
            do {
                let raw = try await self.engine.transcribe(samples)
                guard !raw.isEmpty else {
                    self.finishDictation()
                    return
                }
                var text = raw
                if cleanupEnabled {
                    text = (try? await self.cleanup.cleanup(raw, context: context)) ?? raw
                }
                PasteService.paste(text, targetBundleID: context.appBundleID)
                self.history.append(
                    DictationRecord(
                        rawText: raw, cleanedText: text,
                        appBundleID: context.appBundleID, appName: context.appName,
                        durationSeconds: duration))
                self.finishDictation()
            } catch {
                NSLog("Velox: dictation failed: \(error)")
                self.finishDictation()
            }
        }
    }

    private func finishDictation() {
        state = .idle
        overlay.hide()
        menuBar?.setState(.idle)
        resumeIfStillHeld()
    }

    /// A press that arrived while we were processing (or warming up) never
    /// re-fires — flagsChanged only triggers on transitions. If the trigger is
    /// still physically down once we're idle again, start recording now so the
    /// rest of the utterance isn't silently lost.
    private func resumeIfStillHeld() {
        guard hotkey.isHeld, state == .idle else { return }
        beginDictation()
    }
}
