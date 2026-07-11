import FluidAudio
import Foundation

/// Wraps FluidAudio's AsrManager (Parakeet TDT v2 English, CoreML/ANE).
/// API notes for this FluidAudio version (verify against .build/checkouts):
///   let models = try await AsrModels.downloadAndLoad(version: .v2)
///   let manager = AsrManager(config: .default, models: models)
///   var state = try TdtDecoderState()
///   let result = try await manager.transcribe(samples, decoderState: &state)
public actor TranscriptionEngine {
    public private(set) var isReady = false

    private var manager: AsrManager?

    public init() {}

    /// Download (first run) + load models. Call once at app launch; ~seconds
    /// when cached. Safe to call repeatedly.
    public func warmUp() async throws {
        if isReady {
            return
        }
        if let manager {
            // A previous warmUp() call already produced a manager but didn't
            // finish marking ready (e.g. it was interrupted) — reuse it.
            try await warmUpInference(using: manager)
            isReady = true
            return
        }

        let models = try await AsrModels.downloadAndLoad(version: .v2)
        let manager = AsrManager(config: .default, models: models)
        self.manager = manager

        try await warmUpInference(using: manager)
        isReady = true
    }

    /// Run a tiny throwaway transcribe (~1s of silence) so the first real
    /// dictation doesn't pay CoreML's first-inference cost.
    private func warmUpInference(using manager: AsrManager) async throws {
        // ~1s of silence at 16kHz. This is a throwaway call purely to pay
        // CoreML's first-inference cost during warmUp — its own result is
        // discarded, so failures here (e.g. a model edge case on degenerate
        // input) must never surface as a warmUp() failure.
        let silence = [Float](repeating: 0, count: 16_000)
        var decoderState = try TdtDecoderState()
        _ = try? await manager.transcribe(silence, decoderState: &decoderState)
    }

    /// Transcribe 16kHz mono Float32 samples. Fresh decoder state per call.
    public func transcribe(_ samples: [Float]) async throws -> String {
        guard isReady, let manager else {
            throw TranscriptionError.notReady
        }
        guard !samples.isEmpty else {
            throw TranscriptionError.emptyAudio
        }

        var decoderState = try TdtDecoderState()
        let result = try await manager.transcribe(samples, decoderState: &decoderState)
        return result.text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Transcribe an audio file (any format — FluidAudio converts internally,
    /// disk-backed for long files). Powers file-transcription mode.
    public func transcribeFile(_ url: URL) async throws -> String {
        guard isReady, let manager else {
            throw TranscriptionError.notReady
        }
        guard FileManager.default.fileExists(atPath: url.path) else {
            throw TranscriptionError.emptyAudio
        }

        var decoderState = try TdtDecoderState()
        let result = try await manager.transcribe(url, decoderState: &decoderState)
        return result.text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

public enum TranscriptionError: Error, Sendable {
    case notReady
    case emptyAudio
}
