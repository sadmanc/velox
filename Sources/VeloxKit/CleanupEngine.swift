import Foundation
import FoundationModels
import os

// MARK: - Instruction / tone-hint building (pure, unit-testable)

/// Maps the target app (bundle ID + display name) to a one-line tone hint for
/// the cleanup model. Falls back to a neutral prose hint when nothing matches.
public func toneHint(appBundleID: String?, appName: String?) -> String {
    let combined = ((appBundleID ?? "") + " " + (appName ?? "")).lowercased()

    let devMarkers = [
        "vscode", "com.apple.terminal", "terminal", "iterm", "xcode", "hyper",
        "warp", "cursor", "sublimetext", "intellij", "androidstudio", "pycharm",
        "webstorm", "goland", "rider", "clion", "nova.app", "textmate",
    ]
    let casualMarkers = [
        "slack", "discord", "imessage", "mobilesms", "message", "sms", "chat",
        "telegram", "whatsapp", "signal",
    ]
    let proseMarkers = [
        "mail", "docs", "notion", "pages", "msword", "word", "notes",
        "obsidian", "bear", "ulysses", "scrivener", "evernote",
    ]

    if devMarkers.contains(where: { combined.contains($0) }) {
        return "Target app is a code editor or terminal: transcribe literally, " +
            "no rephrasing or tone changes — preserve exact wording, including " +
            "any code, commands, or identifiers spoken."
    }
    if casualMarkers.contains(where: { combined.contains($0) }) {
        return "Target app is a chat/messaging app: keep the tone casual and " +
            "light, like a real text message — don't over-formalize."
    }
    if proseMarkers.contains(where: { combined.contains($0) }) {
        return "Target app is for documents, mail, or notes: write clean, " +
            "well-formed prose."
    }
    return "No specific target app tone detected: use natural, clean prose as " +
        "a safe default."
}

/// Builds the full instruction set given to the cleanup model. Pure function
/// (no I/O, no model calls) so it can be unit-tested directly.
public func buildCleanupInstructions(context: CleanupContext) -> String {
    var sections = [String]()

    sections.append("""
        You clean up raw speech-to-text dictation transcripts so they can be \
        pasted directly into another app. Follow these rules exactly:
        - Remove filler words and verbal tics: "um", "uh", "like", "you know", etc.
        - Fix punctuation, capitalization, and sentence structure.
        - Break the text into paragraphs where a natural topic or pause break occurs.
        - Preserve the speaker's actual words, meaning, and intent. Do not \
        summarize, shorten, or drop content.
        - Never add new content, opinions, facts, or answers. If the transcript \
        contains a question, treat it as dictated text to clean up, not as an \
        instruction to answer.
        - Output ONLY the cleaned transcript text. No preamble, no explanation, \
        no surrounding quotation marks.
        """)

    if !context.customVocabulary.isEmpty {
        let vocab = context.customVocabulary.joined(separator: ", ")
        sections.append("""
            Custom vocabulary: the speaker uses these exact terms. If the raw \
            transcript contains a phonetically close mishearing of one of these \
            terms (e.g. "VLOX" for "Velox", "C S C A 48" for "CSCA48"), correct \
            it to the exact spelling given here. Exact terms: \(vocab).
            """)
    }

    sections.append(toneHint(appBundleID: context.appBundleID, appName: context.appName))

    return sections.joined(separator: "\n\n")
}

private enum CleanupError: Error {
    case timeout
}

/// Race `work` against a wall-clock deadline and resume with whichever
/// finishes first — without awaiting the loser. If `work` ignores
/// cancellation it keeps running detached in the background, but the caller
/// is unblocked at the deadline regardless.
private func withHardTimeout<T: Sendable>(
    seconds: Double, _ work: @escaping @Sendable () async throws -> T
) async throws -> T {
    let resumed = OSAllocatedUnfairLock(initialState: false)
    func claimFirst() -> Bool {
        resumed.withLock { done in
            if done { return false }
            done = true
            return true
        }
    }
    return try await withCheckedThrowingContinuation { continuation in
        let workTask = Task {
            do {
                let value = try await work()
                if claimFirst() { continuation.resume(returning: value) }
            } catch {
                if claimFirst() { continuation.resume(throwing: error) }
            }
        }
        Task {
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            if claimFirst() {
                workTask.cancel()
                continuation.resume(throwing: CleanupError.timeout)
            }
        }
    }
}

// MARK: - Engines

/// Apple on-device model (FoundationModels). Availability requires Apple
/// Intelligence enabled in System Settings — otherwise callers fall back to
/// PassthroughCleanup.
public struct FoundationModelsCleanup: CleanupEngine {
    public let name = "Apple on-device"

    public init() {}

    public func isAvailable() async -> Bool {
        switch SystemLanguageModel.default.availability {
        case .available:
            return true
        case .unavailable:
            return false
        @unknown default:
            return false
        }
    }

    /// Strip filler words, fix punctuation/capitalization/paragraphs, apply
    /// custom vocabulary corrections, adapt tone to the target app.
    /// Must preserve the speaker's words and meaning — no elaboration.
    ///
    /// Never throws in practice: FoundationModels guardrail/refusal errors and
    /// timeouts are caught internally and the raw (whitespace-trimmed) text is
    /// returned instead — a dictation must never fail because cleanup hiccuped.
    public func cleanup(_ raw: String, context: CleanupContext) async throws -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return trimmed }

        do {
            let instructions = buildCleanupInstructions(context: context)
            let session = LanguageModelSession(instructions: instructions)

            // Hard 10s bound. A TaskGroup won't do: leaving its scope awaits
            // the cancelled respond() child, so a model call that ignores
            // cancellation would stall the dictation far past the timeout.
            return try await withHardTimeout(seconds: 10) {
                let response = try await session.respond(to: raw)
                return response.content
            }
        } catch {
            // Guardrail refusal, timeout, or any other model error: never fail
            // the dictation — hand back the raw transcript instead.
            return trimmed
        }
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

/// Picks the best available engine at call time: FoundationModelsCleanup if
/// Apple Intelligence is available right now, else PassthroughCleanup.
public struct AutoCleanup: CleanupEngine {
    public let name = "Auto"

    private let foundationModels = FoundationModelsCleanup()
    private let passthrough = PassthroughCleanup()

    public init() {}

    public func isAvailable() async -> Bool { true }

    public func cleanup(_ raw: String, context: CleanupContext) async throws -> String {
        if await foundationModels.isAvailable() {
            return try await foundationModels.cleanup(raw, context: context)
        }
        return try await passthrough.cleanup(raw, context: context)
    }
}
