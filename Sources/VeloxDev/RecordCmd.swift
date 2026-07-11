import AVFoundation
import Foundation
import VeloxKit

/// Record N seconds of mic audio, write a wav next to cwd, print levels.
/// `velox-dev record [seconds]`
func runRecordCmd(_ args: [String]) async {
    let seconds: Double
    if let first = args.first, let parsed = Double(first), parsed > 0 {
        seconds = parsed
    } else {
        seconds = 5
    }

    let granted = await withCheckedContinuation { (continuation: CheckedContinuation<Bool, Never>) in
        AudioRecorder.requestPermission { granted in
            continuation.resume(returning: granted)
        }
    }

    guard granted else {
        print("record: microphone permission denied. Grant it in System Settings → Privacy & Security → Microphone.")
        exit(1)
    }

    let recorder = AudioRecorder()
    recorder.onLevel = { level in
        // Simple stdout meter: a bar scaled 0...40 chars.
        let barWidth = 40
        let filled = min(barWidth, Int(level * Float(barWidth)))
        let bar = String(repeating: "#", count: filled) + String(repeating: "-", count: barWidth - filled)
        print("\r[\(bar)] \(String(format: "%.2f", level))", terminator: "")
        fflush(stdout)
    }

    print("record: recording for \(seconds)s...")

    do {
        try recorder.start()
    } catch AudioRecorderError.permissionDenied {
        print("\nrecord: microphone permission denied.")
        exit(1)
    } catch {
        print("\nrecord: failed to start engine: \(error)")
        exit(1)
    }

    try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))

    let samples = recorder.stop()
    print("")

    guard !samples.isEmpty else {
        print("record: no samples captured.")
        exit(1)
    }

    let outputPath = "/tmp/velox-record-test.wav"
    do {
        try writeWav(samples: samples, sampleRate: 16_000, path: outputPath)
    } catch {
        print("record: failed to write wav: \(error)")
        exit(1)
    }

    print("record: wrote \(samples.count) samples to \(outputPath)")
    print("verify with: afplay \(outputPath)")
}

/// Write 16-bit PCM mono WAV from Float32 samples in [-1, 1].
private func writeWav(samples: [Float], sampleRate: UInt32, path: String) throws {
    var int16Samples = [Int16](repeating: 0, count: samples.count)
    for i in 0..<samples.count {
        let clamped = max(-1.0, min(1.0, samples[i]))
        int16Samples[i] = Int16(clamped * Float(Int16.max))
    }

    let bytesPerSample: UInt32 = 2
    let channelCount: UInt32 = 1
    let byteRate = sampleRate * channelCount * bytesPerSample
    let blockAlign = UInt16(channelCount * bytesPerSample)
    let dataSize = UInt32(int16Samples.count * Int(bytesPerSample))
    let riffChunkSize = 36 + dataSize

    var data = Data()
    data.append(contentsOf: Array("RIFF".utf8))
    data.append(contentsOf: littleEndianBytes(riffChunkSize))
    data.append(contentsOf: Array("WAVE".utf8))

    data.append(contentsOf: Array("fmt ".utf8))
    data.append(contentsOf: littleEndianBytes(UInt32(16))) // fmt chunk size
    data.append(contentsOf: littleEndianBytes(UInt16(1))) // PCM
    data.append(contentsOf: littleEndianBytes(UInt16(channelCount)))
    data.append(contentsOf: littleEndianBytes(sampleRate))
    data.append(contentsOf: littleEndianBytes(byteRate))
    data.append(contentsOf: littleEndianBytes(blockAlign))
    data.append(contentsOf: littleEndianBytes(UInt16(bytesPerSample * 8)))

    data.append(contentsOf: Array("data".utf8))
    data.append(contentsOf: littleEndianBytes(dataSize))

    int16Samples.withUnsafeBufferPointer { buffer in
        buffer.baseAddress?.withMemoryRebound(to: UInt8.self, capacity: buffer.count * 2) { rawPtr in
            data.append(rawPtr, count: buffer.count * 2)
        }
    }

    try data.write(to: URL(fileURLWithPath: path), options: .atomic)
}

private func littleEndianBytes(_ value: UInt32) -> [UInt8] {
    [
        UInt8(value & 0xFF),
        UInt8((value >> 8) & 0xFF),
        UInt8((value >> 16) & 0xFF),
        UInt8((value >> 24) & 0xFF),
    ]
}

private func littleEndianBytes(_ value: UInt16) -> [UInt8] {
    [UInt8(value & 0xFF), UInt8((value >> 8) & 0xFF)]
}
