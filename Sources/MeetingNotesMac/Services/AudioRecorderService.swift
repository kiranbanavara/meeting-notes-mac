import AVFoundation
import Foundation

enum AudioRecorderError: LocalizedError {
    case microphonePermissionDenied
    case couldNotCreateRecorder
    case couldNotStartRecording

    var errorDescription: String? {
        switch self {
        case .microphonePermissionDenied:
            return "Microphone permission is denied. Enable it in System Settings > Privacy & Security > Microphone."
        case .couldNotCreateRecorder:
            return "Could not create audio recorder."
        case .couldNotStartRecording:
            return "Could not start recording."
        }
    }
}

@MainActor
final class AudioRecorderService: NSObject, ObservableObject {
    private var recorder: AVAudioRecorder?

    var isRecording: Bool {
        recorder?.isRecording ?? false
    }

    func requestMicrophonePermissionIfNeeded() async -> Bool {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized:
            return true
        case .notDetermined:
            return await AVCaptureDevice.requestAccess(for: .audio)
        case .denied, .restricted:
            return false
        @unknown default:
            return false
        }
    }

    func startRecording(to fileURL: URL) throws {
        let settings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
            AVSampleRateKey: 16_000,
            AVNumberOfChannelsKey: 1,
            AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
        ]

        recorder = try? AVAudioRecorder(url: fileURL, settings: settings)
        guard recorder != nil else {
            throw AudioRecorderError.couldNotCreateRecorder
        }
        recorder?.prepareToRecord()
        guard recorder?.record() == true else {
            throw AudioRecorderError.couldNotStartRecording
        }
    }

    func stopRecording() {
        recorder?.stop()
        recorder = nil
    }
}
