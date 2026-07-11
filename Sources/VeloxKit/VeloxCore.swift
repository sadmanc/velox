import Foundation

// Shared types for all Velox modules. This file is the interface contract —
// module implementations must not change these without updating all users.

public enum TriggerKey: String, Codable, CaseIterable, Sendable {
    case fn
    case rightCommand

    public var displayName: String {
        switch self {
        case .fn: return "fn (Globe)"
        case .rightCommand: return "Right ⌘"
        }
    }
}

public enum VeloxState: Equatable, Sendable {
    case idle
    case recording
    case processing
}

public struct DictationRecord: Codable, Identifiable, Equatable, Sendable {
    public let id: UUID
    public let date: Date
    public let rawText: String
    public let cleanedText: String
    public let appBundleID: String?
    public let appName: String?
    public let durationSeconds: Double

    public init(
        id: UUID = UUID(), date: Date = Date(), rawText: String, cleanedText: String,
        appBundleID: String?, appName: String?, durationSeconds: Double
    ) {
        self.id = id
        self.date = date
        self.rawText = rawText
        self.cleanedText = cleanedText
        self.appBundleID = appBundleID
        self.appName = appName
        self.durationSeconds = durationSeconds
    }
}

/// How the cleanup pass should voice the text. `.auto` picks per app category
/// (Wisprflow-style: Email/Work/Other → formal, Personal messaging → casual);
/// anything else is a manual global override. Code editors/terminals always
/// get literal transcription regardless.
public enum ToneSetting: String, Codable, CaseIterable, Sendable {
    case auto
    case formal
    case casual
    case veryCasual
    case excited

    public var displayName: String {
        switch self {
        case .auto: return "Auto (by app)"
        case .formal: return "Formal"
        case .casual: return "Casual"
        case .veryCasual: return "Very casual"
        case .excited: return "Excited"
        }
    }
}

public struct CleanupContext: Sendable {
    /// Bundle ID of the app the text will be pasted into (tone hint).
    public let appBundleID: String?
    public let appName: String?
    /// Proper nouns the user taught Velox (e.g. "CSCA48", "MATA22", "UTSC").
    public let customVocabulary: [String]
    /// Manual tone override; `.auto` derives tone from the app category.
    public let tone: ToneSetting

    public init(
        appBundleID: String?, appName: String?, customVocabulary: [String],
        tone: ToneSetting = .auto
    ) {
        self.appBundleID = appBundleID
        self.appName = appName
        self.customVocabulary = customVocabulary
        self.tone = tone
    }
}

/// Turns a raw ASR transcript into clean, well-punctuated text.
public protocol CleanupEngine: Sendable {
    var name: String { get }
    func isAvailable() async -> Bool
    func cleanup(_ raw: String, context: CleanupContext) async throws -> String
}

public enum VeloxPaths {
    public static var appSupport: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Velox", isDirectory: true)
    }
}
