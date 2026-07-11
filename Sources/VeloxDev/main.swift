import Foundation

// Dev harness: exercises one module at a time from the CLI.
// Usage: velox-dev <hotkey|record|transcribe|cleanup|paste|overlay> [args...]

let args = Array(CommandLine.arguments.dropFirst())

switch args.first {
case "hotkey":
    await runHotkeyCmd(Array(args.dropFirst()))
case "record":
    await runRecordCmd(Array(args.dropFirst()))
case "transcribe":
    await runTranscribeCmd(Array(args.dropFirst()))
case "cleanup":
    await runCleanupCmd(Array(args.dropFirst()))
case "paste":
    await runPasteCmd(Array(args.dropFirst()))
case "overlay":
    await runOverlayCmd(Array(args.dropFirst()))
default:
    print("usage: velox-dev <hotkey|record|transcribe|cleanup|paste|overlay> [args...]")
    exit(1)
}
