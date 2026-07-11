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

    // MARK: toneHint

    check(
        toneHint(appBundleID: "com.microsoft.VSCode", appName: "Visual Studio Code")
            .lowercased().contains("literal"),
        "VS Code gets literal tone")
    check(
        toneHint(appBundleID: "com.apple.Terminal", appName: "Terminal")
            .lowercased().contains("literal"),
        "Terminal gets literal tone")
    check(
        toneHint(appBundleID: "com.tinyspeck.slackmacgap", appName: "Slack")
            .lowercased().contains("casual"),
        "Slack gets casual tone")
    check(
        toneHint(appBundleID: "com.apple.mail", appName: "Mail")
            .lowercased().contains("prose"),
        "Mail gets prose tone")
    check(
        toneHint(appBundleID: "notion.id", appName: "Notion")
            .lowercased().contains("prose"),
        "Notion gets prose tone")

    let fallback = toneHint(appBundleID: "com.unknown.someapp", appName: "SomeRandomApp")
    check(!fallback.isEmpty, "fallback tone hint non-empty")
    check(!fallback.lowercased().contains("literal"), "fallback isn't literal")
    check(!fallback.lowercased().contains("casual"), "fallback isn't casual")

    // MARK: PassthroughCleanup

    let engine = PassthroughCleanup()
    let context = CleanupContext(appBundleID: nil, appName: nil, customVocabulary: [])
    let trimmed = (try? await engine.cleanup("  hello world  \n", context: context)) ?? ""
    checkEqual(trimmed, "hello world", "passthrough trims whitespace")
    let available = await engine.isAvailable()
    check(available, "passthrough always available")
}
