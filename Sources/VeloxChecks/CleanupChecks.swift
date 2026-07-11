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

    // MARK: PassthroughCleanup

    let engine = PassthroughCleanup()
    let context = CleanupContext(appBundleID: nil, appName: nil, customVocabulary: [])
    let trimmed = (try? await engine.cleanup("  hello world  \n", context: context)) ?? ""
    checkEqual(trimmed, "hello world", "passthrough trims whitespace")
    let available = await engine.isAvailable()
    check(available, "passthrough always available")
}
