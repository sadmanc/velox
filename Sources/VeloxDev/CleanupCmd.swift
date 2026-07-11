import Foundation
import VeloxKit

/// Run a raw transcript through the cleanup engine, print before/after.
/// `velox-dev cleanup "<raw text>" [appBundleID]`
func runCleanupCmd(_ args: [String]) async {
    guard let raw = args.first, !raw.isEmpty else {
        print("usage: velox-dev cleanup \"<raw text>\" [appBundleID]")
        exit(1)
    }
    let bundleID = args.count > 1 ? args[1] : nil

    let fmAvailable = await FoundationModelsCleanup().isAvailable()
    print("cleanup: FoundationModels availability = \(fmAvailable ? "available" : "unavailable")")

    let engineName = fmAvailable ? "Apple on-device" : "Raw transcript"
    print("cleanup: engine chosen = \(engineName)")

    let context = CleanupContext(appBundleID: bundleID, appName: nil, customVocabulary: [])
    let engine = AutoCleanup()

    print("cleanup: before -> \(raw)")
    do {
        let cleaned = try await engine.cleanup(raw, context: context)
        print("cleanup: after  -> \(cleaned)")
    } catch {
        print("cleanup: FAILED -> \(error)")
        exit(1)
    }
}
