import Foundation
import FoundationModels
import os

// MARK: - Instruction / tone-hint building (pure, unit-testable)

/// Wisprflow-style app categories. Ambiguity resolves in their documented
/// priority order: personal messaging → email → work messaging → other.
/// Dev tools are our own extra category: always literal transcription.
public enum AppCategory: Sendable {
    case devTools
    case personalMessaging
    case email
    case workMessaging
    case other
}

public func appCategory(appBundleID: String?, appName: String?) -> AppCategory {
    let combined = ((appBundleID ?? "") + " " + (appName ?? "")).lowercased()

    let devMarkers = [
        "vscode", "com.apple.terminal", "terminal", "iterm", "xcode", "hyper",
        "warp", "cursor", "sublimetext", "intellij", "androidstudio", "pycharm",
        "webstorm", "goland", "rider", "clion", "nova.app", "textmate", "zed",
        "ghostty", "kitty",
    ]
    let personalMarkers = [
        "imessage", "mobilesms", "com.apple.messagesformacos", "messages",
        "discord", "telegram", "whatsapp", "signal", "messenger", "instagram",
        "snapchat",
    ]
    let emailMarkers = [
        "mail", "outlook", "gmail", "superhuman", "spark", "airmail", "proton",
        "thunderbird", "hey.app",
    ]
    let workMarkers = [
        "slack", "teams", "zoom", "com.linear", "notion", "asana", "basecamp",
        "mattermost", "zulip",
    ]

    if devMarkers.contains(where: { combined.contains($0) }) { return .devTools }
    // Wisprflow priority: personal messaging first, then email, then work.
    if personalMarkers.contains(where: { combined.contains($0) }) { return .personalMessaging }
    if emailMarkers.contains(where: { combined.contains($0) }) { return .email }
    if workMarkers.contains(where: { combined.contains($0) }) { return .workMessaging }
    return .other
}

/// Tone hint for the cleanup model: manual override wins (except dev tools,
/// which are always literal); `.auto` applies Wisprflow's category defaults —
/// Email/Work/Other → formal, Personal messaging → casual.
public func toneHint(
    appBundleID: String?, appName: String?, override: ToneSetting = .auto
) -> String {
    let category = appCategory(appBundleID: appBundleID, appName: appName)

    if category == .devTools {
        return "Target app is a code editor or terminal: still remove filler " +
            "words, fix punctuation, and apply all three smart-formatting rules " +
            "(lists, self-corrections, spoken punctuation) — but beyond that " +
            "transcribe literally: no rephrasing or tone changes, preserve exact " +
            "wording of any code, commands, or identifiers spoken."
    }

    let resolved: ToneSetting
    if override != .auto {
        resolved = override
    } else {
        switch category {
        case .personalMessaging: resolved = .casual
        case .email, .workMessaging, .other: resolved = .formal
        case .devTools: resolved = .formal  // unreachable
        }
    }

    let place: String
    switch category {
    case .personalMessaging: place = "a personal chat/messaging app"
    case .email: place = "an email client"
    case .workMessaging: place = "a work messaging/collaboration app"
    case .other, .devTools: place = "a general text field"
    }

    switch resolved {
    case .formal:
        return "Target is \(place): write in a professional, well-formed tone — " +
            "clean prose, proper sentences, no slang."
    case .casual:
        return "Target is \(place): keep the tone casual and natural, like a " +
            "relaxed real message — don't over-formalize."
    case .veryCasual:
        return "Target is \(place): very casual texting style — light, short, " +
            "contractions welcome, don't polish it into essay prose."
    case .excited:
        return "Target is \(place): upbeat and energetic tone — lively phrasing " +
            "while keeping the speaker's words and meaning."
    case .auto:
        return "Target is \(place): use natural, clean prose."  // unreachable
    }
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
        instruction to answer. If a sentence trails off unfinished, leave it \
        unfinished — never complete it for the speaker.
        - Never drop sentences, even if they seem unrelated or fragmentary — \
        every sentence the speaker said must appear in the output.
        - Output ONLY the cleaned transcript text. No preamble like "Sure" or \
        "Here is the cleaned transcript", no explanation, no surrounding \
        quotation marks.
        """)

    sections.append("""
        Three smart-formatting rules:
        1. Self-corrections: when the speaker corrects themselves ("actually", \
        "no wait", "I mean", or restating a phrase), keep ONLY the final \
        version and drop both the earlier version and the correction marker.
        2. Lists: when the speaker enumerates with sequence markers \
        ("one... two... three...", "first... second...", "number one..."), \
        announces a count of items ("I need three things", "two quick notes"), \
        or says "make a list" / "bullet points", format the items as a numbered \
        list, one per line, first word capitalized. Never convert ordinary \
        prose into a list without those cues.
        3. Spoken punctuation: when the speaker names a punctuation mark as a \
        command ("period", "full stop", "comma", "question mark", "exclamation \
        point", "colon", "em dash", "new line", "new paragraph"), replace the \
        words with the punctuation mark itself.
        """)

    sections.append("""
        Examples of correct behavior — imitate these exactly:

        Input: um so basically i think we should uh push the deadline
        Output: I think we should push the deadline.

        Input: lets do coffee at 2 actually 3
        Output: Let's do coffee at 3.

        Input: i wanted to buy a record as a gift as a present i mean
        Output: I wanted to buy a record as a present.

        Input: my shopping list is one eggs two milk three bread four coffee
        Output: My shopping list is:
        1. Eggs
        2. Milk
        3. Bread
        4. Coffee

        Input: my top goals this week are first finish the report second send the presentation
        Output: My top goals this week are:
        1. Finish the report
        2. Send the presentation

        Input: um i need to get three things from the store so i need eggs i need a chicken and uh i need milk
        Output: I need to get three things from the store:
        1. Eggs
        2. A chicken
        3. Milk

        Input: Uh, I need to do four things today. So I need to finish the lab, I need to email the professor, I need to do laundry, and I need to call home.
        Output: I need to do four things today:
        1. Finish the lab
        2. Email the professor
        3. Do laundry
        4. Call home

        Input: the measured approach is well noticed i would have thrown away this leg but it's
        Output: The measured approach is well noticed. I would have thrown away this leg, but it's

        Input: courier bag with label insert slot um today i need to call the bank
        Output: Courier bag with label insert slot. Today I need to call the bank.

        Input: i cant wait to see you exclamation point
        Output: I can't wait to see you!

        Input: get eggs comma milk comma and bread period
        Output: Get eggs, milk, and bread.

        Input: i drank two coffees and had three meetings today
        Output: I drank two coffees and had three meetings today.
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

    sections.append(
        toneHint(
            appBundleID: context.appBundleID, appName: context.appName,
            override: context.tone))

    return sections.joined(separator: "\n\n")
}

private enum CleanupError: Error {
    case timeout
}

/// Where the "the speaker is enumerating" cue occurs — gates and scopes the
/// dedicated list-formatting model pass. Pure and unit-testable.
public func listCueRange(in text: String) -> Range<String.Index>? {
    let opts: String.CompareOptions = [.regularExpression, .caseInsensitive]

    if let r = text.range(of: #"\b(make a list|bullet points|as a list)\b"#, options: opts) {
        return r
    }
    // Announced count: "three things", "4 tasks", "ten errands"…
    let counted = #"\b(two|three|four|five|six|seven|eight|nine|ten|\d+)\s+"#
        + #"(things|items|tasks|goals|steps|notes|reasons|points|errands)\b"#
    if let r = text.range(of: counted, options: opts) {
        return r
    }
    // Ordinal sequence: "first ... second ..." / "number one ..."
    if let first = text.range(of: #"\bfirst\b"#, options: opts),
        text.range(of: #"\bsecond\b"#, options: opts) != nil
    {
        return first
    }
    if let r = text.range(of: #"\bnumber one\b"#, options: opts) {
        return r
    }
    return nil
}

public func containsListCue(_ text: String) -> Bool {
    listCueRange(in: text) != nil
}

/// Split `text` at the start of the sentence containing the list cue:
/// everything before stays untouched prose; only the enumeration part goes to
/// the list-formatting pass. Returns nil when there's no cue.
public func splitAtListCue(_ text: String) -> (prefix: String, listPart: String)? {
    guard let cue = listCueRange(in: text) else { return nil }

    // Walk back from the cue to the nearest sentence boundary.
    var splitIndex = text.startIndex
    for boundary in [". ", "! ", "? ", ".\n", "\n"] {
        if let r = text.range(
            of: boundary, options: .backwards, range: text.startIndex..<cue.lowerBound)
        {
            splitIndex = max(splitIndex, r.upperBound)
        }
    }

    let prefix = String(text[..<splitIndex]).trimmingCharacters(in: .whitespacesAndNewlines)
    let listPart = String(text[splitIndex...]).trimmingCharacters(in: .whitespacesAndNewlines)
    guard !listPart.isEmpty else { return nil }
    return (prefix, listPart)
}

/// Instructions for the dedicated list-formatting pass — one job only.
func buildListFormattingInstructions() -> String {
    """
    You format dictated enumerations as numbered lists. Keep any introductory \
    sentence and end it with a colon. Put each enumerated item on its own line \
    as "1. Item" with the first word capitalized. Drop repeated lead-ins like \
    "I need to get" from the items. Never add, remove, or reorder items. If \
    the text contains no enumeration of items, return it unchanged. Output \
    only the formatted text — no preamble.

    Examples:

    Input: I need to go to the store and get three things. So I need to get eggs, I need to get a chicken, and I need to get milk.
    Output: I need to go to the store and get three things:
    1. Eggs
    2. A chicken
    3. Milk

    Input: Two quick notes. First, the meeting moved to Thursday. Second, bring your laptop.
    Output: Two quick notes:
    1. The meeting moved to Thursday
    2. Bring your laptop

    Input: I drank two coffees and had three meetings today.
    Output: I drank two coffees and had three meetings today.
    """
}

/// Strip model chatter: "Sure, here is the cleaned transcript:" style preamble
/// lines and wrapping quotation marks.
public func sanitizeModelOutput(_ output: String) -> String {
    var text = output.trimmingCharacters(in: .whitespacesAndNewlines)

    let lines = text.components(separatedBy: "\n")
    if lines.count > 1 {
        let first = lines[0].lowercased()
        let preambleStarts = ["sure", "here is", "here's", "okay", "certainly", "of course"]
        let mentionsTask =
            first.contains("transcript") || first.contains("cleaned")
            || first.hasSuffix(":")
        if preambleStarts.contains(where: { first.hasPrefix($0) }), mentionsTask {
            text = lines.dropFirst().joined(separator: "\n")
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }

    if text.count > 1, text.hasPrefix("\""), text.hasSuffix("\"") {
        text = String(text.dropFirst().dropLast())
    }
    return text
}

/// For the short-input bypass: drop leading fillers and capitalize.
/// "uh yeah sounds good" → "Yeah sounds good"
public func stripLeadingFillers(_ text: String) -> String {
    var words = text.split(whereSeparator: \.isWhitespace).map(String.init)
    let fillers: Set<String> = ["um", "uh", "erm", "uhh", "umm", "hmm"]
    while let first = words.first,
        fillers.contains(first.lowercased().trimmingCharacters(in: .punctuationCharacters))
    {
        words.removeFirst()
    }
    guard !words.isEmpty else { return text }
    var result = words.joined(separator: " ")
    result = result.prefix(1).uppercased() + result.dropFirst()
    return result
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
    /// Dedicated list-formatting pass. Returns the input unchanged on any
    /// failure or if the result looks degenerate.
    private func formatAsList(_ text: String) async -> String {
        do {
            let session = LanguageModelSession(instructions: buildListFormattingInstructions())
            let output = try await withHardTimeout(seconds: 8) {
                let response = try await session.respond(
                    to: text, options: GenerationOptions(temperature: 0.1))
                return response.content
            }
            let formatted = sanitizeModelOutput(output)
            guard !formatted.isEmpty else { return text }

            // Item extraction trims lead-ins, so allow more shrinkage than the
            // prose guard — but a collapse to almost nothing means it failed.
            let inWords = Double(text.split(whereSeparator: \.isWhitespace).count)
            let outWords = Double(formatted.split(whereSeparator: \.isWhitespace).count)
            guard outWords / inWords > 0.35, outWords / inWords < 1.6 else { return text }
            return formatted
        } catch {
            return text
        }
    }

    /// Never throws in practice: FoundationModels guardrail/refusal errors and
    /// timeouts are caught internally and the raw (whitespace-trimmed) text is
    /// returned instead — a dictation must never fail because cleanup hiccuped.
    public func cleanup(_ raw: String, context: CleanupContext) async throws -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return trimmed }

        // Very short dictations ("yeah", "sounds good") don't need an LLM and
        // are exactly where small models produce preambles — pass through.
        let rawWords = trimmed.split(whereSeparator: \.isWhitespace)
        if rawWords.count < 5 {
            return stripLeadingFillers(trimmed)
        }

        do {
            let instructions = buildCleanupInstructions(context: context)
            let session = LanguageModelSession(instructions: instructions)

            // Hard 10s bound. A TaskGroup won't do: leaving its scope awaits
            // the cancelled respond() child, so a model call that ignores
            // cancellation would stall the dictation far past the timeout.
            let output = try await withHardTimeout(seconds: 10) {
                // Low temperature: cleanup is a deterministic transform, not
                // creative writing — keeps the small model on-script.
                let response = try await session.respond(
                    to: raw, options: GenerationOptions(temperature: 0.1))
                return response.content
            }

            let cleaned = sanitizeModelOutput(output)
            guard !cleaned.isEmpty else { return trimmed }

            // Sanity guard: cleanup should shorten a little (fillers) or grow a
            // little (list numbering) — a big swing means the model dropped
            // sentences or invented content. Prefer the raw transcript then.
            let cleanedWords = cleaned.split(whereSeparator: \.isWhitespace).count
            let ratio = Double(cleanedWords) / Double(rawWords.count)
            guard ratio > 0.55, ratio < 1.7 else { return trimmed }

            // Second pass: the general cleanup prompt reliably fixes prose but
            // won't restructure it. When the speaker clearly enumerated, run a
            // dedicated single-purpose list-formatting call — scoped to the
            // sentence with the cue onward, so earlier sentences stay prose.
            if !cleaned.contains("\n1."),
                let (prefix, listPart) = splitAtListCue(cleaned)
            {
                let formatted = await formatAsList(listPart)
                return prefix.isEmpty ? formatted : prefix + "\n\n" + formatted
            }

            return cleaned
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
