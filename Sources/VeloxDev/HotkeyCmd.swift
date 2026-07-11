import CoreFoundation
import Foundation
import VeloxKit

/// Install the tap and print press/release timestamps until Ctrl-C.
/// `velox-dev hotkey [fn|rightCommand]`
@MainActor
func runHotkeyCmd(_ args: [String]) async {
    let trigger: TriggerKey
    switch args.first?.lowercased() {
    case nil, "fn":
        trigger = .fn
    case "rightcommand", "right-command", "rcmd":
        trigger = .rightCommand
    case .some(let other):
        print("usage: velox-dev hotkey [fn|rightCommand]  (unknown trigger '\(other)')")
        exit(1)
    }

    if HotkeyMonitor.hasPermission() {
        print("Input Monitoring: granted")
    } else {
        print("Input Monitoring: NOT granted — requesting…")
        if HotkeyMonitor.requestPermission() {
            print("Input Monitoring: granted")
        } else {
            print("""
            macOS has been asked to add this binary to the Input Monitoring list.
            Grant it manually: System Settings → Privacy & Security → Input Monitoring
            → enable your terminal app (and/or velox-dev), then re-run this command.
            """)
            exit(1)
        }
    }

    var pressedAtMs: Int64?
    let monitor = HotkeyMonitor(trigger: trigger)
    monitor.onPress = {
        let now = epochMs()
        pressedAtMs = now
        print("PRESS \(now)")
        fflush(stdout)
    }
    monitor.onRelease = {
        let now = epochMs()
        if let pressed = pressedAtMs {
            print("RELEASE \(now) (held \(now - pressed) ms)")
        } else {
            print("RELEASE \(now)")
        }
        pressedAtMs = nil
        fflush(stdout)
    }

    do {
        try monitor.start()
    } catch HotkeyError.permissionDenied {
        print("hotkey: Input Monitoring permission denied — grant it in System Settings and re-run.")
        exit(1)
    } catch {
        print("hotkey: failed to create the event tap (\(error)). Is Input Monitoring granted for this binary?")
        exit(1)
    }

    print("Monitoring \(trigger.displayName) — hold and release it to see PRESS/RELEASE lines. Ctrl-C to exit.")
    fflush(stdout)

    // The tap's run-loop source is on the main run loop, so the main run
    // loop must actually run (dispatchMain() alone would never service it).
    // This never returns; Ctrl-C (SIGINT) terminates the process.
    runMainRunLoopForever()
}

/// CFRunLoopRun is marked noasync, so park the main thread from a
/// synchronous frame. We're on the main thread (@MainActor caller), the tap
/// source is installed on the main run loop, and nothing awaits past this.
private func runMainRunLoopForever() -> Never {
    while true {
        CFRunLoopRun()
    }
}

private func epochMs() -> Int64 {
    Int64((Date().timeIntervalSince1970 * 1000).rounded())
}
