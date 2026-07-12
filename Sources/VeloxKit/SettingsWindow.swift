import AppKit
import AVFoundation
import FoundationModels
import SwiftUI

/// Settings UI: trigger key picker, cleanup on/off, custom-vocabulary editor
/// (add/remove proper nouns), permission status rows (mic / Input Monitoring /
/// Accessibility / Apple Intelligence) with "Open System Settings" buttons,
/// and the "Press fn key to: Do Nothing" reminder.
public struct SettingsWindowView: View {
    @ObservedObject var settings: SettingsStore
    @StateObject private var permissions = PermissionsStatus()
    @State private var newVocabTerm = ""

    public init(settings: SettingsStore) {
        self.settings = settings
    }

    public var body: some View {
        Form {
            Section("Trigger") {
                Picker("Hold to dictate", selection: $settings.trigger) {
                    ForEach(TriggerKey.allCases, id: \.self) { key in
                        Text(key.displayName).tag(key)
                    }
                }
            }

            Section("Cleanup") {
                Toggle("Clean up transcripts with on-device AI", isOn: $settings.cleanupEnabled)
                Picker("Tone", selection: $settings.tone) {
                    ForEach(ToneSetting.allCases, id: \.self) { tone in
                        Text(tone.displayName).tag(tone)
                    }
                }
                .disabled(!settings.cleanupEnabled)
                Text(
                    settings.tone == .auto
                        ? "Auto matches the app: formal in email and work apps, casual in personal messages, literal in code editors."
                        : "Forced for every app (code editors and terminals stay literal)."
                )
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            Section("Custom Vocabulary") {
                vocabularyEditor
            }

            Section("Permissions") {
                permissionRow(
                    title: "Microphone",
                    detail: "Needed to record what you say.",
                    status: permissions.microphone,
                    settingsURL: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone"
                )
                permissionRow(
                    title: "Input Monitoring",
                    detail: "Lets Velox detect the trigger key system-wide.",
                    status: permissions.inputMonitoring,
                    settingsURL: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent"
                )
                permissionRow(
                    title: "Accessibility",
                    detail: "Lets Velox paste text into the focused app.",
                    status: permissions.accessibility,
                    settingsURL: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
                )
                permissionRow(
                    title: "Apple Intelligence",
                    detail: "Enable in System Settings → Apple Intelligence & Siri "
                        + "for on-device cleanup. Without it, Velox pastes the raw transcript.",
                    status: permissions.appleIntelligence,
                    settingsURL: "x-apple.systempreferences:com.apple.Siri-Settings.extension"
                )
            }

            Section("Setup") {
                calloutBox
            }
        }
        .formStyle(.grouped)
        .frame(minWidth: 420, maxWidth: 640)
        .frame(maxWidth: .infinity, minHeight: 400)
        .onAppear { permissions.refresh() }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in
            permissions.refresh()
        }
    }

    // MARK: - Custom vocabulary

    private var vocabularyEditor: some View {
        VStack(alignment: .leading, spacing: 8) {
            if settings.customVocabulary.isEmpty {
                Text("No custom terms yet.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(settings.customVocabulary, id: \.self) { term in
                    HStack {
                        Text(term)
                        Spacer()
                        Button {
                            removeVocabTerm(term)
                        } label: {
                            Image(systemName: "minus.circle.fill")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.borderless)
                        .help("Remove \(term)")
                    }
                }
            }

            HStack {
                TextField("Add a term (e.g. CSCA48)", text: $newVocabTerm)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit(addVocabTerm)
                Button("Add", action: addVocabTerm)
                    .disabled(newVocabTerm.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
    }

    private func addVocabTerm() {
        let trimmed = newVocabTerm.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        guard !settings.customVocabulary.contains(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame })
        else {
            newVocabTerm = ""
            return
        }
        settings.customVocabulary.append(trimmed)
        newVocabTerm = ""
    }

    private func removeVocabTerm(_ term: String) {
        settings.customVocabulary.removeAll { $0 == term }
    }

    // MARK: - Permissions

    private func permissionRow(
        title: String, detail: String, status: PermissionDotStatus, settingsURL: String
    ) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Circle()
                .fill(status.color)
                .frame(width: 8, height: 8)
                .padding(.top, 5)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).fontWeight(.medium)
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button("Open Settings") {
                openSystemSettings(urlString: settingsURL)
            }
            .controlSize(.small)
        }
        .padding(.vertical, 2)
    }

    private func openSystemSettings(urlString: String) {
        guard let url = URL(string: urlString) else { return }
        NSWorkspace.shared.open(url)
    }

    // MARK: - Setup callout

    private var calloutBox: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 2) {
                Text("Required one-time setup")
                    .fontWeight(.medium)
                Text(
                    "System Settings → Keyboard → \"Press 🌐 key to\" → set to Do Nothing. "
                        + "Otherwise macOS intercepts the trigger key before Velox sees it."
                )
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
        .padding(8)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.orange.opacity(0.12)))
    }
}

// MARK: - Permission status

enum PermissionDotStatus {
    case ok
    case warning
    case off

    var color: Color {
        switch self {
        case .ok: return .green
        case .warning: return .yellow
        case .off: return .red
        }
    }
}

@MainActor
final class PermissionsStatus: ObservableObject {
    @Published var microphone: PermissionDotStatus = .off
    @Published var inputMonitoring: PermissionDotStatus = .off
    @Published var accessibility: PermissionDotStatus = .off
    @Published var appleIntelligence: PermissionDotStatus = .off

    /// Re-checks every permission. Cheap, synchronous OS calls — safe to run
    /// on every window activation.
    func refresh() {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized:
            microphone = .ok
        case .notDetermined:
            microphone = .warning
        case .denied, .restricted:
            microphone = .off
        @unknown default:
            microphone = .off
        }

        inputMonitoring = HotkeyMonitor.hasPermission() ? .ok : .off
        accessibility = PasteService.hasAccessibilityPermission(prompt: false) ? .ok : .off

        switch SystemLanguageModel.default.availability {
        case .available:
            appleIntelligence = .ok
        case .unavailable:
            appleIntelligence = .off
        @unknown default:
            appleIntelligence = .off
        }
    }
}

// MARK: - Presenter

@MainActor
public enum SettingsWindowPresenter {
    private static var window: NSWindow?
    private static var delegate: SettingsWindowDelegate?

    /// Open (or focus) the settings window. App is LSUIElement, so activate
    /// the app when presenting and set activationPolicy handling as needed.
    public static func show(settings: SettingsStore) {
        NSApp.activate(ignoringOtherApps: true)

        if let window {
            window.makeKeyAndOrderFront(nil)
            return
        }

        let hosting = NSHostingController(rootView: SettingsWindowView(settings: settings))
        let newWindow = NSWindow(contentViewController: hosting)
        newWindow.title = "Velox Settings"
        newWindow.styleMask = [.titled, .closable, .miniaturizable]
        newWindow.isReleasedWhenClosed = false
        newWindow.center()

        let windowDelegate = SettingsWindowDelegate {
            SettingsWindowPresenter.window = nil
            SettingsWindowPresenter.delegate = nil
        }
        newWindow.delegate = windowDelegate
        delegate = windowDelegate

        window = newWindow
        newWindow.makeKeyAndOrderFront(nil)
    }
}

@MainActor
private final class SettingsWindowDelegate: NSObject, NSWindowDelegate {
    private let onClose: () -> Void

    init(onClose: @escaping () -> Void) {
        self.onClose = onClose
    }

    func windowWillClose(_ notification: Notification) {
        onClose()
    }
}
