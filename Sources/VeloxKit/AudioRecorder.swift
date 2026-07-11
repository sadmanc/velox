import AVFoundation
import Foundation

/// Captures microphone audio while the trigger key is held.
/// Output: 16kHz mono Float32 samples (what Parakeet expects).
public final class AudioRecorder: @unchecked Sendable {
    /// Called ~30x/sec with a 0...1 RMS-ish level for the waveform UI.
    /// Invoked on an arbitrary queue — hop to MainActor in the caller.
    public var onLevel: (@Sendable (Float) -> Void)?

    /// Target output format Parakeet expects.
    private static let targetSampleRate: Double = 16_000
    private static let levelThrottleInterval: TimeInterval = 1.0 / 30.0

    private let engine = AVAudioEngine()
    private let bufferLock = NSLock()
    private var accumulatedBuffers: [AVAudioPCMBuffer] = []
    private var tapFormat: AVAudioFormat?
    private var isRunning = false
    private var lastLevelEmit: TimeInterval = 0

    public init() {
        // Pre-touch the engine's input node so the audio HAL / graph is
        // warmed up before the first start() — keeps hold-to-talk latency low.
        _ = engine.inputNode
    }

    /// Start capturing. Throws AudioRecorderError.permissionDenied /
    /// .engineStartFailed. Idempotent while running.
    public func start() throws {
        if isRunning {
            return
        }

        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized:
            break
        case .notDetermined, .denied, .restricted:
            throw AudioRecorderError.permissionDenied
        @unknown default:
            throw AudioRecorderError.permissionDenied
        }

        bufferLock.lock()
        accumulatedBuffers.removeAll()
        bufferLock.unlock()
        lastLevelEmit = 0

        let inputNode = engine.inputNode
        let nativeFormat = inputNode.inputFormat(forBus: 0)
        guard nativeFormat.sampleRate > 0, nativeFormat.channelCount > 0 else {
            throw AudioRecorderError.engineStartFailed
        }
        tapFormat = nativeFormat

        inputNode.removeTap(onBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: nativeFormat) { [weak self] buffer, _ in
            self?.handleTap(buffer: buffer)
        }

        engine.prepare()
        do {
            try engine.start()
        } catch {
            inputNode.removeTap(onBus: 0)
            throw AudioRecorderError.engineStartFailed
        }

        isRunning = true
    }

    /// Stop capturing and return all 16kHz mono samples since start().
    public func stop() -> [Float] {
        guard isRunning else { return [] }
        isRunning = false

        engine.inputNode.removeTap(onBus: 0)
        engine.stop()

        bufferLock.lock()
        let buffers = accumulatedBuffers
        accumulatedBuffers.removeAll()
        bufferLock.unlock()

        guard let sourceFormat = tapFormat, !buffers.isEmpty else {
            return []
        }

        return Self.convertToTargetFormat(buffers: buffers, sourceFormat: sourceFormat)
    }

    /// Ask for mic permission if undetermined. Completion on main queue.
    public static func requestPermission(_ completion: @escaping @Sendable (Bool) -> Void) {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized:
            DispatchQueue.main.async { completion(true) }
        case .denied, .restricted:
            DispatchQueue.main.async { completion(false) }
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .audio) { granted in
                DispatchQueue.main.async { completion(granted) }
            }
        @unknown default:
            DispatchQueue.main.async { completion(false) }
        }
    }

    // MARK: - Tap callback (audio thread — keep this short, never block)

    private func handleTap(buffer: AVAudioPCMBuffer) {
        guard let copy = Self.copyBuffer(buffer) else { return }

        bufferLock.lock()
        accumulatedBuffers.append(copy)
        bufferLock.unlock()

        guard let onLevel else { return }

        let now = ProcessInfo.processInfo.systemUptime
        if now - lastLevelEmit < Self.levelThrottleInterval {
            return
        }
        lastLevelEmit = now

        let level = Self.computeLevel(buffer: buffer)
        onLevel(level)
    }

    // MARK: - Helpers

    /// Copy a tap buffer since the engine reuses/reclaims the original after
    /// the callback returns.
    private static func copyBuffer(_ buffer: AVAudioPCMBuffer) -> AVAudioPCMBuffer? {
        guard let copy = AVAudioPCMBuffer(
            pcmFormat: buffer.format,
            frameCapacity: buffer.frameCapacity
        ) else { return nil }
        copy.frameLength = buffer.frameLength

        let channelCount = Int(buffer.format.channelCount)
        if let src = buffer.floatChannelData, let dst = copy.floatChannelData {
            let frameCount = Int(buffer.frameLength)
            for channel in 0..<channelCount {
                dst[channel].update(from: src[channel], count: frameCount)
            }
        } else if let src = buffer.int16ChannelData, let dst = copy.int16ChannelData {
            let frameCount = Int(buffer.frameLength)
            for channel in 0..<channelCount {
                dst[channel].update(from: src[channel], count: frameCount)
            }
        } else {
            return nil
        }
        return copy
    }

    /// RMS over the buffer's first channel, mapped to a perceptually nicer
    /// 0...1 range via sqrt scaling so quiet speech still visibly moves the
    /// waveform.
    private static func computeLevel(buffer: AVAudioPCMBuffer) -> Float {
        let frameCount = Int(buffer.frameLength)
        guard frameCount > 0 else { return 0 }

        var sumSquares: Float = 0
        if let channelData = buffer.floatChannelData {
            let samples = channelData[0]
            for i in 0..<frameCount {
                let sample = samples[i]
                sumSquares += sample * sample
            }
        } else if let channelData = buffer.int16ChannelData {
            let samples = channelData[0]
            for i in 0..<frameCount {
                let sample = Float(samples[i]) / Float(Int16.max)
                sumSquares += sample * sample
            }
        } else {
            return 0
        }

        let rms = sqrt(sumSquares / Float(frameCount))
        // sqrt-scale the RMS itself (perceptual/loudness-ish curve) and clamp.
        let perceptual = sqrt(min(rms, 1.0))
        return min(max(perceptual, 0), 1)
    }

    /// Convert accumulated native-format buffers to 16kHz mono Float32 using
    /// AVAudioConverter. Utterances are seconds long, so convert-on-stop is
    /// fine — no need to stream-convert.
    private static func convertToTargetFormat(
        buffers: [AVAudioPCMBuffer], sourceFormat: AVAudioFormat
    ) -> [Float] {
        guard let targetFormat = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: targetSampleRate,
            channels: 1,
            interleaved: false
        ) else { return [] }

        guard let converter = AVAudioConverter(from: sourceFormat, to: targetFormat) else {
            return []
        }

        var bufferIndex = 0
        var output: [Float] = []
        var conversionError: NSError?
        var reachedEnd = false

        while !reachedEnd {
            let outputCapacity = AVAudioFrameCount(4096)
            guard let outBuffer = AVAudioPCMBuffer(
                pcmFormat: targetFormat, frameCapacity: outputCapacity
            ) else { break }

            let status = converter.convert(to: outBuffer, error: &conversionError) { _, inputStatus in
                if bufferIndex < buffers.count {
                    let buf = buffers[bufferIndex]
                    bufferIndex += 1
                    inputStatus.pointee = .haveData
                    return buf
                } else {
                    inputStatus.pointee = .endOfStream
                    return nil
                }
            }

            switch status {
            case .haveData:
                if let channelData = outBuffer.floatChannelData {
                    let frameCount = Int(outBuffer.frameLength)
                    output.append(contentsOf: UnsafeBufferPointer(start: channelData[0], count: frameCount))
                }
            case .inputRanDry:
                continue
            case .endOfStream, .error:
                reachedEnd = true
            @unknown default:
                reachedEnd = true
            }
        }

        return output
    }
}

public enum AudioRecorderError: Error, Sendable {
    case permissionDenied
    case engineStartFailed
}
