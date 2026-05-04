import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @ObservedObject var viewModel: MeetingNotesViewModel
    @State private var isDropTargeted = false
    @State private var showSettings = false

    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 12) {
                Button(viewModel.isRecording ? "Stop Recording" : "Start Recording") {
                    Task { await viewModel.toggleRecording() }
                }

                Button("Import Audio File") {
                    viewModel.importAudioFileFromPicker()
                }

                Button("Import Transcript (.txt)") {
                    viewModel.importTranscriptFileFromPicker()
                }

                Button("Transcribe Latest") {
                    Task { await viewModel.transcribeLatest() }
                }

                Button("Generate Notes") {
                    Task { await viewModel.summarizeTranscript() }
                }

                Spacer()

                Button {
                    showSettings = true
                } label: {
                    Label("Settings", systemImage: "gearshape")
                }
                .help("Open settings")
            }

            dropZone

            HStack {
                Text("Audio: \(viewModel.latestAudioPath)")
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer()
                Text("Status: \(viewModel.status)")
            }
            .font(.caption)
            .foregroundStyle(.secondary)

            HStack {
                Text("Transcript File: \(viewModel.latestTranscriptPath)")
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer()
            }
            .font(.caption)
            .foregroundStyle(.secondary)

            HStack {
                Text("Notes File: \(viewModel.latestNotesPath)")
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer()
            }
            .font(.caption)
            .foregroundStyle(.secondary)

            HStack(spacing: 12) {
                VStack(alignment: .leading) {
                    Text("Transcript")
                        .font(.headline)
                    TextEditor(text: $viewModel.transcript)
                        .font(.system(.body, design: .monospaced))
                        .border(Color.gray.opacity(0.3))
                }

                VStack(alignment: .leading) {
                    Text("Meeting Notes")
                        .font(.headline)
                    TextEditor(text: $viewModel.notes)
                        .font(.system(.body, design: .default))
                        .border(Color.gray.opacity(0.3))
                }
            }
        }
        .padding(16)
        .sheet(isPresented: $showSettings) {
            SettingsView(viewModel: viewModel)
        }
    }

    private var dropZone: some View {
        RoundedRectangle(cornerRadius: 10)
            .strokeBorder(
                isDropTargeted ? Color.accentColor : Color.gray.opacity(0.5),
                style: StrokeStyle(lineWidth: isDropTargeted ? 2 : 1, dash: [6])
            )
            .frame(height: 72)
            .overlay(
                Text("Drop audio files or transcript (.txt/.md) here")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            )
            .onDrop(of: [UTType.fileURL.identifier], isTargeted: $isDropTargeted, perform: handleDrop)
    }

    private func handleDrop(_ providers: [NSItemProvider]) -> Bool {
        guard let provider = providers.first(where: { $0.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) }) else {
            return false
        }

        provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
            if let data = item as? Data, let url = URL(dataRepresentation: data, relativeTo: nil) {
                Task { @MainActor in viewModel.importDroppedFile(from: url) }
                return
            }
            if let url = item as? URL {
                Task { @MainActor in viewModel.importDroppedFile(from: url) }
                return
            }
            if let url = item as? NSURL, let converted = url as URL? {
                Task { @MainActor in viewModel.importDroppedFile(from: converted) }
            }
        }
        return true
    }
}
