import Foundation
import FoundationModels

/// Apple on-device model (FoundationModels). Availability requires Apple
/// Intelligence enabled in System Settings — otherwise callers fall back to
/// PassthroughCleanup.
public struct FoundationModelsCleanup: CleanupEngine {
    public let name = "Apple on-device"

    public init() {}

    public func isAvailable() async -> Bool {
        fatalError("unimplemented stub")
    }

    /// Strip filler words, fix punctuation/capitalization/paragraphs, apply
    /// custom vocabulary corrections, adapt tone to the target app.
    /// Must preserve the speaker's words and meaning — no elaboration.
    public func cleanup(_ raw: String, context: CleanupContext) async throws -> String {
        fatalError("unimplemented stub")
    }
}

/// No-op fallback: returns the raw ASR text (light whitespace tidy only).
public struct PassthroughCleanup: CleanupEngine {
    public let name = "Raw transcript"

    public init() {}

    public func isAvailable() async -> Bool { true }

    public func cleanup(_ raw: String, context: CleanupContext) async throws -> String {
        raw.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

/// Picks the best available engine at call time.
public struct AutoCleanup: CleanupEngine {
    public let name = "Auto"

    public init() {}

    public func isAvailable() async -> Bool { true }

    public func cleanup(_ raw: String, context: CleanupContext) async throws -> String {
        fatalError("unimplemented stub")
    }
}
