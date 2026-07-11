import AVFoundation
import Foundation
import VeloxKit

/// Transcribe an audio file through TranscriptionEngine, print text+latency.
/// `velox-dev transcribe <file>`
func runTranscribeCmd(_ args: [String]) async {
    guard let path = args.first else {
        print("usage: velox-dev transcribe <audio-file>")
        exit(1)
    }
    let url = URL(fileURLWithPath: path)
    guard FileManager.default.fileExists(atPath: url.path) else {
        print("transcribe: file not found -> \(url.path)")
        exit(1)
    }

    let audioDuration: Double
    do {
        let audioFile = try AVAudioFile(forReading: url)
        audioDuration = Double(audioFile.length) / audioFile.processingFormat.sampleRate
    } catch {
        audioDuration = 0
    }

    let engine = TranscriptionEngine()

    do {
        let warmUpStart = Date()
        try await engine.warmUp()
        let warmUpElapsed = Date().timeIntervalSince(warmUpStart)
        print(String(format: "transcribe: warmUp = %.2fs", warmUpElapsed))

        let transcribeStart = Date()
        let text = try await engine.transcribeFile(url)
        let transcribeElapsed = Date().timeIntervalSince(transcribeStart)

        print("transcribe: text -> \(text)")
        print(String(format: "transcribe: latency = %.3fs", transcribeElapsed))
        if audioDuration > 0, transcribeElapsed > 0 {
            let realtimeFactor = audioDuration / transcribeElapsed
            print(String(format: "transcribe: audio duration = %.3fs", audioDuration))
            print(String(format: "transcribe: realtime factor = %.2fx", realtimeFactor))
        }
        exit(0)
    } catch {
        print("transcribe: FAILED -> \(error)")
        exit(3)
    }
}
