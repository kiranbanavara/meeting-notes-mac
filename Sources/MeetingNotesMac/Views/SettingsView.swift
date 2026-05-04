import SwiftUI

struct SettingsView: View {
    @ObservedObject var viewModel: MeetingNotesViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Settings")
                .font(.title2)
                .bold()

            Group {
                HStack {
                    Text("Whisper Binary")
                        .frame(width: 120, alignment: .leading)
                    TextField("/opt/homebrew/bin/whisper-cli", text: $viewModel.config.whisperBinaryPath)
                }

                HStack {
                    Text("Whisper Model")
                        .frame(width: 120, alignment: .leading)
                    TextField("/full/path/to/ggml-base.en.bin", text: $viewModel.config.whisperModelPath)
                }

                HStack {
                    Text("Provider")
                        .frame(width: 120, alignment: .leading)
                    Picker("Provider", selection: $viewModel.config.llmProvider) {
                        ForEach(LLMProvider.allCases) { provider in
                            Text(provider.displayName).tag(provider)
                        }
                    }
                    .onChange(of: viewModel.config.llmProvider) { newProvider in
                        viewModel.updateLLMProvider(newProvider)
                    }
                }

                HStack {
                    Text("LLM Base URL")
                        .frame(width: 120, alignment: .leading)
                    TextField(baseURLPlaceholder, text: $viewModel.config.llmBaseURL)
                }

                HStack {
                    Text("LLM Model")
                        .frame(width: 120, alignment: .leading)
                    TextField(modelPlaceholder, text: $viewModel.config.llmModel)
                }

                HStack {
                    Text("Model Preset")
                        .frame(width: 120, alignment: .leading)
                    if modelPresetOptions.isEmpty {
                        Text("No presets for this provider")
                            .foregroundStyle(.secondary)
                        Spacer()
                    } else {
                        Picker("Model Preset", selection: $viewModel.config.llmModel) {
                            ForEach(modelPresetOptions, id: \.self) { model in
                                Text(model).tag(model)
                            }
                        }
                        .pickerStyle(.menu)
                    }
                }

                HStack {
                    Text("LLM API Key")
                        .frame(width: 120, alignment: .leading)
                    SecureField(apiKeyPlaceholder, text: $viewModel.config.llmAPIKey)
                }
            }

            HStack {
                Spacer()
                Button("Open Storage Folder") {
                    viewModel.openStorageFolder()
                }
                Button("Save") {
                    viewModel.saveConfig()
                    dismiss()
                }
            }
        }
        .padding(16)
        .frame(minWidth: 760)
        .textFieldStyle(.roundedBorder)
    }

    private var baseURLPlaceholder: String {
        switch viewModel.config.llmProvider {
        case .openAI:
            return "https://api.openai.com/v1"
        case .gemini:
            return "https://generativelanguage.googleapis.com/v1beta"
        case .ollama:
            return "http://127.0.0.1:11434/v1"
        case .openAICompatible:
            return "https://your-provider.example/v1"
        }
    }

    private var modelPlaceholder: String {
        switch viewModel.config.llmProvider {
        case .openAI:
            return "gpt-4o-mini"
        case .gemini:
            return "gemini-1.5-flash"
        case .ollama:
            return "llama3.1:8b"
        case .openAICompatible:
            return "provider-model-name"
        }
    }

    private var modelPresetOptions: [String] {
        let presets: [String]
        switch viewModel.config.llmProvider {
        case .openAI:
            presets = ["gpt-4o-mini", "gpt-4.1-mini", "gpt-4.1", "o4-mini"]
        case .gemini:
            presets = ["gemini-2.5-flash", "gemini-2.5-pro", "gemini-1.5-flash"]
        case .ollama:
            presets = ["qwen3:30b", "qwen3:14b", "llama3.1:8b", "mistral:7b"]
        case .openAICompatible:
            presets = []
        }

        let current = viewModel.config.llmModel.trimmingCharacters(in: .whitespacesAndNewlines)
        if !current.isEmpty && !presets.contains(current) {
            return [current] + presets
        }
        return presets
    }

    private var apiKeyPlaceholder: String {
        switch viewModel.config.llmProvider {
        case .openAI, .openAICompatible:
            return "sk-..."
        case .gemini:
            return "AIza..."
        case .ollama:
            return "(optional for local)"
        }
    }
}
