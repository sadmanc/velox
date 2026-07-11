import AppKit
import Foundation
import VeloxKit

/// Wait 3s (focus a text field elsewhere), then paste the given text and
/// verify pasteboard restoration. `velox-dev paste "<text>"`
func runPasteCmd(_ args: [String]) async {
    guard let text = args.first, !text.isEmpty else {
        print("usage: velox-dev paste \"<text>\"")
        exit(1)
    }

    let hasPermission = await PasteService.hasAccessibilityPermission(prompt: false)
    print("accessibility permission: \(hasPermission ? "granted" : "NOT granted")")
    if !hasPermission {
        print(
            "Accessibility is required to synthesize \u{2318}V. Prompting now — "
                + "grant it in System Settings \u{2192} Privacy & Security \u{2192} "
                + "Accessibility, then re-run this command."
        )
        await PasteService.hasAccessibilityPermission(prompt: true)
        return
    }

    let frontmost = await PasteService.frontmostApp()
    print("frontmost app: \(frontmost.name ?? "unknown") (\(frontmost.bundleID ?? "unknown bundle id"))")

    print("put existing content on your clipboard, focus a text field, you have 3s...")
    try? await Task.sleep(nanoseconds: 3_000_000_000)

    let priorContent = NSPasteboard.general.string(forType: .string)

    await PasteService.paste(text)

    try? await Task.sleep(nanoseconds: 1_000_000_000)

    let afterContent = NSPasteboard.general.string(forType: .string)
    if afterContent == priorContent {
        print("pasteboard restored to prior content: yes")
    } else {
        print("pasteboard restored to prior content: NO")
        print("  expected: \(priorContent ?? "<nil>")")
        print("  actual:   \(afterContent ?? "<nil>")")
    }
}
