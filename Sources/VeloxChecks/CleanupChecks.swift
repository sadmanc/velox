import Foundation
import VeloxKit

func runCleanupChecks() async {
    // MARK: buildCleanupInstructions

    let vocabContext = CleanupContext(
        appBundleID: nil, appName: nil,
        customVocabulary: ["CSCA48", "Velox", "UTSC"])
    let vocabInstructions = buildCleanupInstructions(context: vocabContext)
    check(vocabInstructions.contains("CSCA48"), "instructions include CSCA48")
    check(vocabInstructions.contains("Velox"), "instructions include Velox")
    check(vocabInstructions.contains("UTSC"), "instructions include UTSC")

    let emptyContext = CleanupContext(appBundleID: nil, appName: nil, customVocabulary: [])
    let emptyInstructions = buildCleanupInstructions(context: emptyContext)
    check(
        !emptyInstructions.lowercased().contains("custom vocabulary"),
        "no vocabulary section when empty")
    check(
        emptyInstructions.lowercased().contains("never add"),
        "instructions forbid adding content")

    // Smart-formatting sections (Wisprflow parity)
    check(
        emptyInstructions.lowercased().contains("self-corrections"),
        "instructions include backtrack rule")
    check(
        emptyInstructions.contains("one... two... three..."),
        "instructions include list sequence markers")
    check(
        emptyInstructions.lowercased().contains("never convert ordinary prose into a list"),
        "list rule guards against over-triggering")
    check(
        emptyInstructions.lowercased().contains("spoken punctuation"),
        "instructions include spoken punctuation commands")

    // MARK: toneHint

    check(
        toneHint(appBundleID: "com.microsoft.VSCode", appName: "Visual Studio Code")
            .lowercased().contains("literal"),
        "VS Code gets literal tone")
    check(
        toneHint(appBundleID: "com.apple.Terminal", appName: "Terminal")
            .lowercased().contains("literal"),
        "Terminal gets literal tone")
    // Wisprflow category defaults: personal messaging → casual;
    // email/work/other → formal.
    check(
        toneHint(appBundleID: "com.hnc.Discord", appName: "Discord")
            .lowercased().contains("casual"),
        "Discord (personal messaging) gets casual tone")
    check(
        toneHint(appBundleID: "com.apple.MobileSMS", appName: "Messages")
            .lowercased().contains("casual"),
        "iMessage gets casual tone")
    check(
        toneHint(appBundleID: "com.tinyspeck.slackmacgap", appName: "Slack")
            .lowercased().contains("professional"),
        "Slack (work messaging) defaults formal")
    check(
        toneHint(appBundleID: "com.apple.mail", appName: "Mail")
            .lowercased().contains("professional"),
        "Mail (email) defaults formal")

    let fallback = toneHint(appBundleID: "com.unknown.someapp", appName: "SomeRandomApp")
    check(!fallback.isEmpty, "fallback tone hint non-empty")
    check(!fallback.lowercased().contains("literal"), "fallback isn't literal")
    check(fallback.lowercased().contains("professional"), "fallback (other) defaults formal")

    // Manual override wins over category defaults…
    check(
        toneHint(appBundleID: "com.hnc.Discord", appName: "Discord", override: .formal)
            .lowercased().contains("professional"),
        "override formal beats Discord casual default")
    check(
        toneHint(appBundleID: "com.apple.mail", appName: "Mail", override: .veryCasual)
            .lowercased().contains("texting"),
        "override very-casual beats Mail formal default")
    check(
        toneHint(appBundleID: "com.apple.mail", appName: "Mail", override: .excited)
            .lowercased().contains("energetic"),
        "override excited applies")
    // …except in dev tools, which stay literal no matter what.
    check(
        toneHint(appBundleID: "com.microsoft.VSCode", appName: "Code", override: .excited)
            .lowercased().contains("literal"),
        "dev tools stay literal despite override")

    // Category priority: personal messaging beats work markers.
    checkEqual(
        appCategory(appBundleID: "com.hnc.Discord", appName: "Discord") == .personalMessaging,
        true, "Discord categorized personal messaging")

    // MARK: Output hygiene + short-input helpers

    checkEqual(
        sanitizeModelOutput("Sure, here is the cleaned transcript:\n\nYeah."),
        "Yeah.", "preamble line stripped")
    checkEqual(
        sanitizeModelOutput("Here's the cleaned text:\nGet eggs and milk."),
        "Get eggs and milk.", "here's-preamble stripped")
    checkEqual(
        sanitizeModelOutput("\"Hello there.\""), "Hello there.", "wrapping quotes stripped")
    checkEqual(
        sanitizeModelOutput("Sure, I'll be there at 3.\nSee you then."),
        "Sure, I'll be there at 3.\nSee you then.",
        "genuine 'Sure' content NOT stripped")
    checkEqual(
        stripLeadingFillers("uh yeah sounds good"), "Yeah sounds good",
        "leading filler dropped + capitalized")
    checkEqual(
        stripLeadingFillers("Um, no."), "No.", "leading um with punctuation dropped")

    // Dev tools keep filler-stripping despite literal mode; announced-count
    // list cue present in instructions.
    check(
        toneHint(appBundleID: "com.microsoft.VSCode", appName: "Code")
            .lowercased().contains("remove filler"),
        "dev tools literal mode still strips fillers")
    check(
        emptyInstructions.contains("I need three things"),
        "announced-count list cue in instructions")
    check(
        emptyInstructions.lowercased().contains("never drop sentences"),
        "instructions forbid dropping sentences")

    // MARK: List-cue detector

    check(
        containsListCue("I need to get three things from the store"),
        "announced count triggers list cue")
    check(containsListCue("make a list of groceries"), "explicit ask triggers list cue")
    check(
        containsListCue("First, finish the lab. Second, email the prof."),
        "first/second ordinals trigger list cue")
    check(
        !containsListCue("I drank two coffees and had three meetings today"),
        "quantities in prose do NOT trigger list cue")
    check(
        !containsListCue("the first time I saw it I was amazed"),
        "lone 'first' does NOT trigger list cue")

    // Cue-scoped splitting: sentences before the cue stay prose.
    if let (prefix, listPart) = splitAtListCue(
        "Testing, testing. Distributed by Mercks Limited, Hong Kong. I need to go to the "
            + "grocery store today. I need to get four things. So I need eggs. I need milk.")
    {
        check(
            prefix.hasSuffix("grocery store today."),
            "split keeps narrative sentences in prefix")
        check(
            listPart.hasPrefix("I need to get four things."),
            "split starts list part at the cue sentence")
    } else {
        check(false, "splitAtListCue finds the four-things cue")
    }
    checkEqual(
        splitAtListCue("Nothing enumerated here at all.") == nil, true,
        "no cue -> no split")
    if let (prefix2, listPart2) = splitAtListCue("I need three things: eggs, milk, bread.") {
        check(prefix2.isEmpty, "cue in first sentence -> empty prefix")
        check(listPart2.hasPrefix("I need three things"), "whole text is list part")
    } else {
        check(false, "cue-at-start still splits")
    }

    // MARK: PassthroughCleanup

    let engine = PassthroughCleanup()
    let context = CleanupContext(appBundleID: nil, appName: nil, customVocabulary: [])
    let trimmed = (try? await engine.cleanup("  hello world  \n", context: context)) ?? ""
    checkEqual(trimmed, "hello world", "passthrough trims whitespace")
    let available = await engine.isAvailable()
    check(available, "passthrough always available")
}
