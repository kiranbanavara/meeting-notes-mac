import Foundation

enum LLMProvider: String, Codable, CaseIterable, Identifiable {
    case openAI = "openai"
    case gemini = "gemini"
    case ollama = "ollama"
    case openAICompatible = "openai_compatible"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .openAI:
            return "OpenAI"
        case .gemini:
            return "Gemini"
        case .ollama:
            return "Ollama (Local)"
        case .openAICompatible:
            return "OpenAI-Compatible"
        }
    }

    var defaultBaseURL: String {
        switch self {
        case .openAI:
            return "https://api.openai.com/v1"
        case .gemini:
            return "https://generativelanguage.googleapis.com/v1beta"
        case .ollama:
            return "http://127.0.0.1:11434/v1"
        case .openAICompatible:
            return ""
        }
    }

    var defaultModel: String {
        switch self {
        case .openAI:
            return "gpt-4o-mini"
        case .gemini:
            return "gemini-1.5-flash"
        case .ollama:
            return "llama3.1:8b"
        case .openAICompatible:
            return ""
        }
    }
}

struct AppConfig {
    var whisperBinaryPath: String
    var whisperModelPath: String
    var llmProvider: LLMProvider
    var llmBaseURL: String
    var llmModel: String
    var llmAPIKey: String

    static let storageKey = "MeetingNotesConfig"

    static let `default` = AppConfig(
        whisperBinaryPath: "/opt/homebrew/bin/whisper-cli",
        whisperModelPath: "",
        llmProvider: .openAI,
        llmBaseURL: LLMProvider.openAI.defaultBaseURL,
        llmModel: LLMProvider.openAI.defaultModel,
        llmAPIKey: ""
    )
}

extension AppConfig: Codable {
    private enum CodingKeys: String, CodingKey {
        case whisperBinaryPath
        case whisperModelPath
        case llmProvider
        case llmBaseURL
        case llmModel
        case llmAPIKey
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        whisperBinaryPath = try container.decodeIfPresent(String.self, forKey: .whisperBinaryPath) ?? AppConfig.default.whisperBinaryPath
        whisperModelPath = try container.decodeIfPresent(String.self, forKey: .whisperModelPath) ?? AppConfig.default.whisperModelPath
        llmProvider = try container.decodeIfPresent(LLMProvider.self, forKey: .llmProvider) ?? .openAI
        llmBaseURL = try container.decodeIfPresent(String.self, forKey: .llmBaseURL) ?? llmProvider.defaultBaseURL
        llmModel = try container.decodeIfPresent(String.self, forKey: .llmModel) ?? llmProvider.defaultModel
        llmAPIKey = try container.decodeIfPresent(String.self, forKey: .llmAPIKey) ?? ""
    }
}
