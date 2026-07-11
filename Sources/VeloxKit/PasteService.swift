import AppKit
import Foundation

/// Injects text into the frontmost app's focused field:
/// save pasteboard → write text → synthesize ⌘V via CGEvent → restore
/// pasteboard after a short delay. Needs Accessibility permission.
@MainActor
public enum PasteService {
    /// Snapshot of one pasteboard item: every (type, data) pair it carried,
    /// preserving fidelity for rich content (RTF, images, file URLs, etc.),
    /// not just plain text.
    private struct PasteboardItemSnapshot {
        var typeData: [(NSPasteboard.PasteboardType, Data)]
    }

    /// The user's real clipboard awaiting restore. Held across overlapping
    /// pastes so a second dictation never snapshots our own pasted text.
    private static var pendingSnapshot: [PasteboardItemSnapshot]?
    /// Only the restore scheduled by the most recent paste may run.
    private static var restoreGeneration = 0
    /// changeCount right after our write — if it moved by restore time, the
    /// user copied something themselves and we must not clobber it.
    private static var expectedChangeCount = -1

    /// Paste `text` into the focused field of the frontmost app.
    /// If `targetBundleID` is set and a different app is now frontmost
    /// (e.g. a Velox window opened mid-dictation), the ⌘V is skipped and the
    /// text is left on the clipboard instead of being typed into the wrong app.
    public static func paste(_ text: String, targetBundleID: String? = nil) {
        guard !text.isEmpty else { return }
        let pasteboard = NSPasteboard.general

        if let target = targetBundleID,
            let front = NSWorkspace.shared.frontmostApplication?.bundleIdentifier,
            front != target
        {
            restoreGeneration += 1  // cancel any pending restore
            pendingSnapshot = nil
            pasteboard.clearContents()
            pasteboard.setString(text, forType: .string)
            return
        }

        if pendingSnapshot == nil {
            pendingSnapshot = snapshotPasteboard(pasteboard)
        }
        restoreGeneration += 1
        let generation = restoreGeneration

        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        expectedChangeCount = pasteboard.changeCount

        synthesizeCommandV()

        // Restore the user's prior clipboard after giving the target app
        // time to read what we just pasted.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            guard generation == restoreGeneration else { return }  // superseded
            let snapshot = pendingSnapshot ?? []
            pendingSnapshot = nil
            guard pasteboard.changeCount == expectedChangeCount else { return }
            restorePasteboard(pasteboard, snapshot: snapshot)
        }
    }

    /// AXIsProcessTrusted — true if Accessibility is granted.
    /// If `prompt`, shows the system prompt directing to System Settings.
    @discardableResult
    public static func hasAccessibilityPermission(prompt: Bool) -> Bool {
        // Use the raw key string rather than the `kAXTrustedCheckOptionPrompt`
        // global (an Unmanaged<CFString>!) to avoid a Swift 6 concurrency-safety
        // diagnostic on that C constant; the key name itself is stable API.
        let options: NSDictionary = ["AXTrustedCheckOptionPrompt": prompt]
        return AXIsProcessTrustedWithOptions(options)
    }

    /// Frontmost app info for CleanupContext / history.
    public static func frontmostApp() -> (bundleID: String?, name: String?) {
        guard let app = NSWorkspace.shared.frontmostApplication else {
            return (nil, nil)
        }
        return (app.bundleIdentifier, app.localizedName)
    }

    // MARK: - Pasteboard snapshot/restore

    private static func snapshotPasteboard(_ pasteboard: NSPasteboard) -> [PasteboardItemSnapshot] {
        guard let items = pasteboard.pasteboardItems else { return [] }
        return items.map { item in
            var typeData: [(NSPasteboard.PasteboardType, Data)] = []
            for type in item.types {
                if let data = item.data(forType: type) {
                    typeData.append((type, data))
                }
            }
            return PasteboardItemSnapshot(typeData: typeData)
        }
    }

    private static func restorePasteboard(_ pasteboard: NSPasteboard, snapshot: [PasteboardItemSnapshot]) {
        guard !snapshot.isEmpty else {
            pasteboard.clearContents()
            return
        }
        pasteboard.clearContents()
        let newItems: [NSPasteboardItem] = snapshot.map { itemSnapshot in
            let item = NSPasteboardItem()
            for (type, data) in itemSnapshot.typeData {
                item.setData(data, forType: type)
            }
            return item
        }
        pasteboard.writeObjects(newItems)
    }

    // MARK: - Key synthesis

    /// Synthesize ⌘V: keyDown+keyUp for keycode 9 with the command flag set,
    /// posted to the HID event tap (works reliably system-wide; secure input
    /// fields simply ignore synthetic events rather than crashing/hanging).
    private static func synthesizeCommandV() {
        let vKeyCode: CGKeyCode = 9
        let source = CGEventSource(stateID: .hidSystemState)

        guard let keyDown = CGEvent(keyboardEventSource: source, virtualKey: vKeyCode, keyDown: true),
            let keyUp = CGEvent(keyboardEventSource: source, virtualKey: vKeyCode, keyDown: false)
        else {
            return
        }

        keyDown.flags = .maskCommand
        keyUp.flags = .maskCommand

        keyDown.post(tap: .cghidEventTap)
        keyUp.post(tap: .cghidEventTap)
    }
}
