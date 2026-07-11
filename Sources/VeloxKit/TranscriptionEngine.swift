import Foundation

/// Wraps FluidAudio's AsrManager (Parakeet TDT v2 English, CoreML/ANE).
/// API notes for this FluidAudio version (verify against .build/checkouts):
///   let models = try await AsrModels.downloadAndLoad(version: .v2)
///   let manager = AsrManager(config: .default, models: models)
///   var state = try TdtDecoderState()
///   let result = try await manager.transcribe(samples, decoderState: &state)
public actor TranscriptionEngine {
    public private(set) var isReady = false

    public init() {}

    /// Download (first run) + load models. Call once at app launch; ~seconds
    /// when cached. Safe to call repeatedly.
    public func warmUp() async throws {
        fatalError("unimplemented stub")
    }

    /// Transcribe 16kHz mono Float32 samples. Fresh decoder state per call.
    public func transcribe(_ samples: [Float]) async throws -> String {
        fatalError("unimplemented stub")
    }

    /// Transcribe an audio file (any format — FluidAudio converts internally,
    /// disk-backed for long files). Powers file-transcription mode.
    public func transcribeFile(_ url: URL) async throws -> String {
        fatalError("unimplemented stub")
    }
}

public enum TranscriptionError: Error, Sendable {
    case notReady
    case emptyAudio
}
