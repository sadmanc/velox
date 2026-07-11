import SwiftUI

/// Settings UI: trigger key picker, cleanup on/off, custom-vocabulary editor
/// (add/remove proper nouns), permission status rows (mic / Input Monitoring /
/// Accessibility / Apple Intelligence) with "Open System Settings" buttons,
/// and the "Press fn key to: Do Nothing" reminder.
public struct SettingsWindowView: View {
    @ObservedObject var settings: SettingsStore

    public init(settings: SettingsStore) {
        self.settings = settings
    }

    public var body: some View {
        Text("unimplemented stub")
    }
}

@MainActor
public enum SettingsWindowPresenter {
    /// Open (or focus) the settings window. App is LSUIElement, so activate
    /// the app when presenting and set activationPolicy handling as needed.
    public static func show(settings: SettingsStore) {
        fatalError("unimplemented stub")
    }
}
