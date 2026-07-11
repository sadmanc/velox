import Foundation
import VeloxKit

@MainActor
func runStoreChecks() {
    // MARK: HistoryStore

    func tempHistoryURL() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("velox-test-\(UUID().uuidString)")
            .appendingPathComponent("history.json")
    }

    func makeRecord(_ text: String = "hello world") -> DictationRecord {
        DictationRecord(
            rawText: text,
            cleanedText: text,
            appBundleID: "com.apple.TextEdit",
            appName: "TextEdit",
            durationSeconds: 1.5)
    }

    // Append + reload
    do {
        let url = tempHistoryURL()
        let store = HistoryStore(fileURL: url)
        check(store.records.isEmpty, "new history store empty")

        let first = makeRecord("first")
        let second = makeRecord("second")
        store.append(first)
        store.append(second)
        checkEqual(store.records.map(\.rawText), ["second", "first"], "newest first")

        let reloaded = HistoryStore(fileURL: url)
        checkEqual(reloaded.records.map(\.rawText), ["second", "first"], "reload from disk")
        checkEqual(reloaded.records.map(\.id), [second.id, first.id], "ids survive round-trip")

        // Delete
        store.delete(first.id)
        checkEqual(store.records.map(\.rawText), ["second"], "delete removes record")
        let reloaded2 = HistoryStore(fileURL: url)
        checkEqual(reloaded2.records.map(\.rawText), ["second"], "delete persists")

        // Clear
        store.clear()
        check(store.records.isEmpty, "clear empties store")
        check(HistoryStore(fileURL: url).records.isEmpty, "clear persists")
    }

    // Cap at 500
    do {
        let url = tempHistoryURL()
        let store = HistoryStore(fileURL: url)
        for i in 0..<510 {
            store.append(makeRecord("record-\(i)"))
        }
        checkEqual(store.records.count, 500, "capped at 500")
        checkEqual(store.records.first?.rawText, "record-509", "newest kept")
        checkEqual(store.records.last?.rawText, "record-10", "oldest trimmed")
    }

    // Corrupt + missing file resilience
    do {
        let url = tempHistoryURL()
        try? FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? Data("{ not valid json at all".utf8).write(to: url)
        let store = HistoryStore(fileURL: url)
        check(store.records.isEmpty, "corrupt file -> empty store")
        store.append(makeRecord())
        checkEqual(store.records.count, 1, "can append over corrupt file")

        let missing = HistoryStore(fileURL: tempHistoryURL())
        check(missing.records.isEmpty, "missing file -> empty store")
    }

    // MARK: SettingsStore

    func makeSuite(_ name: String) -> UserDefaults {
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    do {
        let defaults = makeSuite("velox-test-\(UUID().uuidString)")
        let store = SettingsStore(defaults: defaults)
        checkEqual(store.trigger, .fn, "default trigger fn")
        check(store.cleanupEnabled, "default cleanup on")
        check(store.dictationEnabled, "default dictation on")
        checkEqual(store.tone, .auto, "default tone auto")
        checkEqual(
            store.customVocabulary,
            ["Velox", "CSCA48", "MATA22", "AST201", "UTSC", "Quercus", "Piazza"],
            "default vocabulary")
    }

    do {
        let suiteName = "velox-test-\(UUID().uuidString)"
        let defaults = makeSuite(suiteName)
        let store1 = SettingsStore(defaults: defaults)
        store1.trigger = .rightCommand
        store1.cleanupEnabled = false
        store1.dictationEnabled = false
        store1.customVocabulary = ["Velox", "Fable"]
        store1.tone = .veryCasual

        let store2 = SettingsStore(defaults: UserDefaults(suiteName: suiteName)!)
        checkEqual(store2.trigger, .rightCommand, "trigger persists")
        check(!store2.cleanupEnabled, "cleanup toggle persists")
        check(!store2.dictationEnabled, "dictation toggle persists")
        checkEqual(store2.tone, .veryCasual, "tone persists")
        checkEqual(store2.customVocabulary, ["Velox", "Fable"], "vocabulary persists")
        checkEqual(
            defaults.string(forKey: "velox.trigger"), "rightCommand", "keys are velox-prefixed")
    }
}
