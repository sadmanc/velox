import AppKit
import Foundation

/// Injects text into the frontmost app's focused field:
/// save pasteboard → write text → synthesize ⌘V via CGEvent → restore
/// pasteboard after a short delay. Needs Accessibility permission.
@MainActor
public enum PasteService {
    /// Paste `text` into the focused field of the frontmost app.
    public static func paste(_ text: String) {
        fatalError("unimplemented stub")
    }

    /// AXIsProcessTrusted — true if Accessibility is granted.
    /// If `prompt`, shows the system prompt directing to System Settings.
    @discardableResult
    public static func hasAccessibilityPermission(prompt: Bool) -> Bool {
        fatalError("unimplemented stub")
    }

    /// Frontmost app info for CleanupContext / history.
    public static func frontmostApp() -> (bundleID: String?, name: String?) {
        fatalError("unimplemented stub")
    }
}
