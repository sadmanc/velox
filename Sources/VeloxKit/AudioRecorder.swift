import AVFoundation
import Foundation

/// Captures microphone audio while the trigger key is held.
/// Output: 16kHz mono Float32 samples (what Parakeet expects).
public final class AudioRecorder: @unchecked Sendable {
    /// Called ~30x/sec with a 0...1 RMS-ish level for the waveform UI.
    /// Invoked on an arbitrary queue — hop to MainActor in the caller.
    public var onLevel: (@Sendable (Float) -> Void)?

    public init() {}

    /// Start capturing. Throws AudioRecorderError.permissionDenied /
    /// .engineStartFailed. Idempotent while running.
    public func start() throws {
        fatalError("unimplemented stub")
    }

    /// Stop capturing and return all 16kHz mono samples since start().
    public func stop() -> [Float] {
        fatalError("unimplemented stub")
    }

    /// Ask for mic permission if undetermined. Completion on main queue.
    public static func requestPermission(_ completion: @escaping @Sendable (Bool) -> Void) {
        fatalError("unimplemented stub")
    }
}

public enum AudioRecorderError: Error, Sendable {
    case permissionDenied
    case engineStartFailed
}
