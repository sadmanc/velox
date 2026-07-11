import Foundation

/// UserDefaults-backed settings. All writes persist immediately.
@MainActor
public final class SettingsStore: ObservableObject {
    @Published public var trigger: TriggerKey {
        didSet { fatalError("unimplemented stub") }
    }
    @Published public var cleanupEnabled: Bool {
        didSet { fatalError("unimplemented stub") }
    }
    /// Proper nouns for ASR correction + cleanup prompt (CSCA48, MATA22, …).
    @Published public var customVocabulary: [String] {
        didSet { fatalError("unimplemented stub") }
    }
    /// Master enable — menu bar toggle.
    @Published public var dictationEnabled: Bool {
        didSet { fatalError("unimplemented stub") }
    }

    public init(defaults: UserDefaults = .standard) {
        fatalError("unimplemented stub")
    }
}
