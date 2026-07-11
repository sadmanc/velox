import Foundation
import FoundationModels

// Go/no-go gate: does Apple's on-device model work in a CLT-built binary?

let model = SystemLanguageModel.default

switch model.availability {
case .available:
    print("GATE-FM: availability = available")
case .unavailable(let reason):
    print("GATE-FM: availability = unavailable(\(reason))")
    exit(2)
}

let semaphore = DispatchSemaphore(value: 0)

Task {
    do {
        let session = LanguageModelSession(instructions: """
        You clean up raw dictation transcripts. Remove filler words (um, uh, like),
        fix punctuation and capitalization, keep the speaker's words and meaning.
        Reply with ONLY the cleaned text.
        """)
        let start = Date()
        let response = try await session.respond(to: """
        um so basically i was thinking that uh we should probably move the meeting to like thursday because uh wednesday im swamped
        """)
        let elapsed = Date().timeIntervalSince(start)
        print("GATE-FM: cleaned -> \(response.content)")
        print(String(format: "GATE-FM: latency = %.2fs", elapsed))
        exit(0)
    } catch {
        print("GATE-FM: FAILED -> \(error)")
        exit(3)
    }
}

semaphore.wait()
