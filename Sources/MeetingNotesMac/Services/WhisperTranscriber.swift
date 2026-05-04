import Foundation

enum WhisperError: LocalizedError {
    case binaryNotFound
    case modelNotFound
    case emptyOutput
    case processFailure(String)
    case audioConversionFailed(String)

    var errorDescription: String? {
        switch self {
        case .binaryNotFound:
            return "Whisper binary not found. Set a valid whisper-cli path."
        case .modelNotFound:
            return "Whisper model not found. Set a valid ggml model path."
        case .emptyOutput:
            return "Whisper returned empty transcript."
        case .processFailure(let output):
            return "Whisper failed: \(output)"
        case .audioConversionFailed(let output):
            return "Audio conversion failed: \(output)"
        }
    }
}

struct WhisperTranscriber {
    func transcribe(audioURL: URL, binaryPath: String, modelPath: String) async throws -> String {
        let fileManager = FileManager.default
        guard fileManager.fileExists(atPath: binaryPath) else { throw WhisperError.binaryNotFound }
        guard fileManager.fileExists(atPath: modelPath) else { throw WhisperError.modelNotFound }

        let preparedAudioURL = try prepareAudioForWhisper(audioURL)
        defer {
            if preparedAudioURL != audioURL {
                try? fileManager.removeItem(at: preparedAudioURL)
            }
        }

        return try await withCheckedThrowingContinuation { continuation in
            let process = Process()
            let outPipe = Pipe()
            let errPipe = Pipe()

            process.executableURL = URL(fileURLWithPath: binaryPath)
            process.arguments = [
                "-m", modelPath,
                "-f", preparedAudioURL.path,
                "-l", "en",
                "-nt"
            ]
            process.standardOutput = outPipe
            process.standardError = errPipe

            process.terminationHandler = { proc in
                let stdout = String(data: outPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
                let stderr = String(data: errPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""

                if proc.terminationStatus != 0 {
                    let merged = (stdout + "\n" + stderr).trimmingCharacters(in: .whitespacesAndNewlines)
                    continuation.resume(throwing: WhisperError.processFailure(merged))
                    return
                }

                let transcript = Self.sanitizeWhisperOutput(stdout)
                if transcript.isEmpty {
                    continuation.resume(throwing: WhisperError.emptyOutput)
                } else {
                    continuation.resume(returning: transcript)
                }
            }

            do {
                try process.run()
            } catch {
                continuation.resume(throwing: error)
            }
        }
    }

    private static func sanitizeWhisperOutput(_ text: String) -> String {
        text
            .split(separator: "\n")
            .map(String.init)
            .filter { line in
                let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
                return !trimmed.isEmpty &&
                    !trimmed.contains("whisper_") &&
                    !trimmed.hasPrefix("system_info") &&
                    !trimmed.hasPrefix("main:") &&
                    !trimmed.hasPrefix("load_backend:") &&
                    !trimmed.hasPrefix("ggml_") &&
                    !trimmed.hasPrefix("whisper_") &&
                    !trimmed.hasPrefix("objc[") &&
                    !trimmed.contains("loaded BLAS backend") &&
                    !trimmed.contains("loaded MTL backend") &&
                    !trimmed.contains("loaded CPU backend")
            }
            .joined(separator: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func prepareAudioForWhisper(_ audioURL: URL) throws -> URL {
        if audioURL.pathExtension.lowercased() == "wav" {
            return audioURL
        }
        return try convertToWav(audioURL)
    }

    private func convertToWav(_ sourceURL: URL) throws -> URL {
        let tempDir = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        let outURL = tempDir.appendingPathComponent("meeting-\(UUID().uuidString).wav")

        let process = Process()
        let outPipe = Pipe()
        let errPipe = Pipe()

        process.executableURL = URL(fileURLWithPath: "/usr/bin/afconvert")
        process.arguments = [
            "-f", "WAVE",
            "-d", "LEI16@16000",
            "-c", "1",
            sourceURL.path,
            outURL.path
        ]
        process.standardOutput = outPipe
        process.standardError = errPipe

        do {
            try process.run()
            process.waitUntilExit()
        } catch {
            throw WhisperError.audioConversionFailed(error.localizedDescription)
        }

        let stdout = String(data: outPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        let stderr = String(data: errPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        let merged = (stdout + "\n" + stderr).trimmingCharacters(in: .whitespacesAndNewlines)

        guard process.terminationStatus == 0 else {
            throw WhisperError.audioConversionFailed(merged)
        }
        return outURL
    }
}
