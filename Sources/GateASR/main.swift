import FluidAudio
import Foundation

// Go/no-go gate: download Parakeet CoreML models, transcribe a file, time it.
// Top-level await — never block the main thread (MainActor deadlock).

let args = CommandLine.arguments
guard args.count > 1 else {
    print("usage: gate-asr <audio-file>")
    exit(1)
}
let url = URL(fileURLWithPath: args[1])

do {
    let t0 = Date()
    let models = try await AsrModels.downloadAndLoad(version: .v2)
    print(String(format: "GATE-ASR: model download+load = %.1fs", Date().timeIntervalSince(t0)))

    let manager = AsrManager(config: .default, models: models)

    var decoderState = try TdtDecoderState()
    let t1 = Date()
    let result = try await manager.transcribe(url, decoderState: &decoderState)
    let elapsed = Date().timeIntervalSince(t1)
    print("GATE-ASR: transcript -> \(result.text)")
    print(String(format: "GATE-ASR: confidence = %.3f", result.confidence))
    print(String(format: "GATE-ASR: transcribe latency = %.3fs", elapsed))
    exit(0)
} catch {
    print("GATE-ASR: FAILED -> \(error)")
    exit(3)
}
