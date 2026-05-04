import Foundation
import AppKit
import UniformTypeIdentifiers

@MainActor
final class MeetingNotesViewModel: ObservableObject {
    @Published var config: AppConfig
    @Published var transcript: String = ""
    @Published var notes: String = ""
    @Published var status: String = "Idle"
    @Published var latestAudioPath: String = ""
    @Published var latestTranscriptPath: String = ""
    @Published var latestNotesPath: String = ""

    private let recorder = AudioRecorderService()
    private let transcriber = WhisperTranscriber()
    private let summarizer = LLMSummarizer()

    private let fileManager = FileManager.default
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init() {
        self.config = MeetingNotesViewModel.loadConfig()
        normalizeProviderDefaultsIfNeeded()
    }

    var isRecording: Bool {
        recorder.isRecording
    }

    func toggleRecording() async {
        if recorder.isRecording {
            recorder.stopRecording()
            status = "Recording stopped"
            return
        }

        let hasPermission = await recorder.requestMicrophonePermissionIfNeeded()
        guard hasPermission else {
            status = AudioRecorderError.microphonePermissionDenied.localizedDescription
            return
        }

        do {
            let url = try nextRecordingURL()
            try recorder.startRecording(to: url)
            latestAudioPath = url.path
            status = "Recording..."
        } catch {
            status = "Recording error: \(error.localizedDescription)"
        }
    }

    func transcribeLatest() async {
        guard !latestAudioPath.isEmpty else {
            status = "No recording found"
            return
        }
        status = "Transcribing..."

        do {
            let text = try await transcriber.transcribe(
                audioURL: URL(fileURLWithPath: latestAudioPath),
                binaryPath: config.whisperBinaryPath,
                modelPath: config.whisperModelPath
            )
            transcript = text
            latestTranscriptPath = try saveTranscript(text)
            status = "Transcription complete"
        } catch {
            status = "Transcription failed: \(error.localizedDescription)"
        }
    }

    func summarizeTranscript() async {
        guard !transcript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            status = "Transcript is empty"
            return
        }
        status = "Generating notes..."

        do {
            notes = try await summarizer.summarize(transcript: transcript, config: config)
            latestNotesPath = try saveNotes(notes)
            status = "Notes generated"
        } catch {
            status = "Summarization failed: \(error.localizedDescription)"
        }
    }

    func saveConfig() {
        do {
            let data = try encoder.encode(config)
            UserDefaults.standard.set(data, forKey: AppConfig.storageKey)
            status = "Config saved"
        } catch {
            status = "Could not save config: \(error.localizedDescription)"
        }
    }

    func updateLLMProvider(_ provider: LLMProvider) {
        config.llmProvider = provider
        config.llmBaseURL = provider.defaultBaseURL
        config.llmModel = provider.defaultModel
        status = "Provider set to \(provider.displayName)"
    }

    func openStorageFolder() {
        do {
            let root = try storageRootDirectory()
            NSWorkspace.shared.open(root)
        } catch {
            status = "Could not open storage folder: \(error.localizedDescription)"
        }
    }

    func importAudioFileFromPicker() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.audio]

        guard panel.runModal() == .OK, let sourceURL = panel.url else { return }
        importAudioFile(from: sourceURL)
    }

    func importTranscriptFileFromPicker() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.plainText]

        guard panel.runModal() == .OK, let sourceURL = panel.url else { return }
        importTranscriptFile(from: sourceURL)
    }

    func importDroppedFile(from sourceURL: URL) {
        let ext = sourceURL.pathExtension.lowercased()
        if ext == "txt" || ext == "md" {
            importTranscriptFile(from: sourceURL)
        } else {
            importAudioFile(from: sourceURL)
        }
    }

    private static func loadConfig() -> AppConfig {
        guard
            let data = UserDefaults.standard.data(forKey: AppConfig.storageKey),
            let config = try? JSONDecoder().decode(AppConfig.self, from: data)
        else {
            return .default
        }
        return config
    }

    private func normalizeProviderDefaultsIfNeeded() {
        if config.llmBaseURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, config.llmProvider != .openAICompatible {
            config.llmBaseURL = config.llmProvider.defaultBaseURL
        }
        if config.llmModel.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            config.llmModel = config.llmProvider.defaultModel
        }
    }

    private func saveTranscript(_ text: String) throws -> String {
        let dir = try transcriptsDirectory()
        let fileURL = dir.appendingPathComponent(sessionStem()).appendingPathExtension("txt")
        try text.write(to: fileURL, atomically: true, encoding: .utf8)
        return fileURL.path
    }

    private func saveNotes(_ text: String) throws -> String {
        let dir = try notesDirectory()
        let fileURL = dir.appendingPathComponent(sessionStem()).appendingPathExtension("md")
        try text.write(to: fileURL, atomically: true, encoding: .utf8)
        return fileURL.path
    }

    private func sessionStem() -> String {
        if !latestAudioPath.isEmpty {
            return URL(fileURLWithPath: latestAudioPath).deletingPathExtension().lastPathComponent
        }
        if !latestTranscriptPath.isEmpty {
            return URL(fileURLWithPath: latestTranscriptPath).deletingPathExtension().lastPathComponent
        }
        let timestamp = ISO8601DateFormatter().string(from: Date()).replacingOccurrences(of: ":", with: "-")
        return "meeting-\(timestamp)"
    }

    private func importAudioFile(from sourceURL: URL) {
        do {
            let dir = try recordingsDirectory()
            let ext = sourceURL.pathExtension.isEmpty ? "m4a" : sourceURL.pathExtension
            let baseName = sourceURL.deletingPathExtension().lastPathComponent
            let destinationURL = uniqueFileURL(in: dir, baseName: baseName, ext: ext)
            try copyFileIfNeeded(from: sourceURL, to: destinationURL)
            latestAudioPath = destinationURL.path
            status = "Audio imported"
        } catch {
            status = "Audio import failed: \(error.localizedDescription)"
        }
    }

    private func importTranscriptFile(from sourceURL: URL) {
        do {
            let transcriptText = try String(contentsOf: sourceURL, encoding: .utf8)
            transcript = transcriptText

            let dir = try transcriptsDirectory()
            let baseName = sourceURL.deletingPathExtension().lastPathComponent
            let destinationURL = uniqueFileURL(in: dir, baseName: baseName, ext: "txt")
            try transcriptText.write(to: destinationURL, atomically: true, encoding: .utf8)
            latestTranscriptPath = destinationURL.path
            status = "Transcript imported"
        } catch {
            status = "Transcript import failed: \(error.localizedDescription)"
        }
    }

    private func copyFileIfNeeded(from sourceURL: URL, to destinationURL: URL) throws {
        if sourceURL.standardizedFileURL == destinationURL.standardizedFileURL { return }
        try fileManager.copyItem(at: sourceURL, to: destinationURL)
    }

    private func uniqueFileURL(in directory: URL, baseName: String, ext: String) -> URL {
        let safeBaseName = sanitizedFileName(baseName)
        var candidate = directory.appendingPathComponent(safeBaseName).appendingPathExtension(ext)
        var counter = 1
        while fileManager.fileExists(atPath: candidate.path) {
            candidate = directory
                .appendingPathComponent("\(safeBaseName)-\(counter)")
                .appendingPathExtension(ext)
            counter += 1
        }
        return candidate
    }

    private func sanitizedFileName(_ text: String) -> String {
        let invalid = CharacterSet(charactersIn: "/:\\?%*|\"<>")
        let cleaned = text.components(separatedBy: invalid).joined(separator: "-")
        return cleaned.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "imported-file" : cleaned
    }

    private func nextRecordingURL() throws -> URL {
        let dir = try recordingsDirectory()
        let timestamp = ISO8601DateFormatter().string(from: Date()).replacingOccurrences(of: ":", with: "-")
        return dir.appendingPathComponent("meeting-\(timestamp).m4a")
    }

    private func recordingsDirectory() throws -> URL {
        let folder = try storageRootDirectory().appendingPathComponent("Recordings", isDirectory: true)
        try fileManager.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    private func transcriptsDirectory() throws -> URL {
        let folder = try storageRootDirectory().appendingPathComponent("Transcripts", isDirectory: true)
        try fileManager.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    private func notesDirectory() throws -> URL {
        let folder = try storageRootDirectory().appendingPathComponent("Notes", isDirectory: true)
        try fileManager.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    private func storageRootDirectory() throws -> URL {
        let appSupport = try fileManager.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let root = appSupport.appendingPathComponent("MeetingNotesMac", isDirectory: true)
        try fileManager.createDirectory(at: root, withIntermediateDirectories: true)
        return root
    }
}
