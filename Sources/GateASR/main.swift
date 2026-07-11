import AVFoundation
import FluidAudio
import Foundation

// Go/no-go gate: download Parakeet CoreML models, transcribe a wav, time it.

func loadSamples16k(_ path: String) throws -> [Float] {
    let file = try AVAudioFile(forReading: URL(fileURLWithPath: path))
    let inFormat = file.processingFormat
    let outFormat = AVAudioFormat(
        commonFormat: .pcmFormatFloat32, sampleRate: 16000, channels: 1, interleaved: false)!
    let inBuffer = AVAudioPCMBuffer(
        pcmFormat: inFormat, frameCapacity: AVAudioFrameCount(file.length))!
    try file.read(into: inBuffer)

    let converter = AVAudioConverter(from: inFormat, to: outFormat)!
    let ratio = 16000.0 / inFormat.sampleRate
    let outCapacity = AVAudioFrameCount(Double(inBuffer.frameLength) * ratio) + 1024
    let outBuffer = AVAudioPCMBuffer(pcmFormat: outFormat, frameCapacity: outCapacity)!

    var fed = false
    var convError: NSError?
    converter.convert(to: outBuffer, error: &convError) { _, status in
        if fed {
            status.pointee = .endOfStream
            return nil
        }
        fed = true
        status.pointee = .haveData
        return inBuffer
    }
    if let convError { throw convError }
    let count = Int(outBuffer.frameLength)
    return Array(UnsafeBufferPointer(start: outBuffer.floatChannelData![0], count: count))
}

let args = CommandLine.arguments
guard args.count > 1 else {
    print("usage: gate-asr <audio-file>")
    exit(1)
}

let semaphore = DispatchSemaphore(value: 0)

Task {
    do {
        let samples = try loadSamples16k(args[1])
        print("GATE-ASR: loaded \(samples.count) samples (\(samples.count / 16000)s)")

        let t0 = Date()
        let models = try await AsrModels.downloadAndLoad()
        print(String(format: "GATE-ASR: model download+load = %.1fs", Date().timeIntervalSince(t0)))

        let manager = AsrManager(config: .default)
        try await manager.initialize(models: models)

        let t1 = Date()
        let result = try await manager.transcribe(samples, source: .microphone)
        let elapsed = Date().timeIntervalSince(t1)
        print("GATE-ASR: transcript -> \(result.text)")
        print(String(format: "GATE-ASR: transcribe latency = %.3fs", elapsed))
        exit(0)
    } catch {
        print("GATE-ASR: FAILED -> \(error)")
        exit(3)
    }
}

semaphore.wait()
