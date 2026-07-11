import Foundation

/// UserDefaults-backed settings. All writes persist immediately.
@MainActor
public final class SettingsStore: ObservableObject {
    private enum Key {
        static let trigger = "velox.trigger"
        static let cleanupEnabled = "velox.cleanupEnabled"
        static let customVocabulary = "velox.customVocabulary"
        static let dictationEnabled = "velox.dictationEnabled"
    }

    public static let defaultCustomVocabulary = [
        "Velox", "CSCA48", "MATA22", "AST201", "UTSC", "Quercus", "Piazza",
    ]

    @Published public var trigger: TriggerKey {
        didSet { defaults.set(trigger.rawValue, forKey: Key.trigger) }
    }
    @Published public var cleanupEnabled: Bool {
        didSet { defaults.set(cleanupEnabled, forKey: Key.cleanupEnabled) }
    }
    /// Proper nouns for ASR correction + cleanup prompt (CSCA48, MATA22, …).
    @Published public var customVocabulary: [String] {
        didSet { defaults.set(customVocabulary, forKey: Key.customVocabulary) }
    }
    /// Master enable — menu bar toggle.
    @Published public var dictationEnabled: Bool {
        didSet { defaults.set(dictationEnabled, forKey: Key.dictationEnabled) }
    }

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        if let rawTrigger = defaults.string(forKey: Key.trigger),
            let storedTrigger = TriggerKey(rawValue: rawTrigger)
        {
            self.trigger = storedTrigger
        } else {
            self.trigger = .fn
        }

        self.cleanupEnabled =
            defaults.object(forKey: Key.cleanupEnabled) as? Bool ?? true

        self.customVocabulary =
            defaults.array(forKey: Key.customVocabulary) as? [String]
            ?? Self.defaultCustomVocabulary

        self.dictationEnabled =
            defaults.object(forKey: Key.dictationEnabled) as? Bool ?? true
    }
}
