import Foundation

enum LLMSummarizerError: LocalizedError {
    case missingAPIKey
    case missingModel
    case invalidBaseURL
    case invalidRequest
    case httpError(Int, String)
    case badResponse
    case missingContent

    var errorDescription: String? {
        switch self {
        case .missingAPIKey:
            return "Missing LLM API key."
        case .missingModel:
            return "Missing LLM model name."
        case .invalidBaseURL:
            return "Invalid LLM base URL."
        case .invalidRequest:
            return "Could not build LLM request."
        case .httpError(let code, let message):
            return "LLM API error (\(code)): \(message)"
        case .badResponse:
            return "LLM response could not be parsed."
        case .missingContent:
            return "LLM returned empty summary."
        }
    }
}

struct LLMSummarizer {
    func summarize(transcript: String, config: AppConfig) async throws -> String {
        let model = config.llmModel.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !model.isEmpty else { throw LLMSummarizerError.missingModel }

        switch config.llmProvider {
        case .gemini:
            return try await summarizeWithGemini(transcript: transcript, config: config, model: model)
        case .openAI, .ollama, .openAICompatible:
            return try await summarizeWithOpenAICompatible(transcript: transcript, config: config, model: model)
        }
    }

    private func summarizeWithOpenAICompatible(transcript: String, config: AppConfig, model: String) async throws -> String {
        guard let url = chatCompletionsURL(from: config.llmBaseURL, provider: config.llmProvider) else {
            throw LLMSummarizerError.invalidBaseURL
        }

        let apiKey = config.llmAPIKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if requiresAPIKey(for: config.llmProvider, url: url), apiKey.isEmpty {
            throw LLMSummarizerError.missingAPIKey
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if !apiKey.isEmpty {
            request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        }

        let payload = ChatRequest(
            model: model,
            messages: [
                .init(role: "system", content: "You produce concise, factual meeting notes."),
                .init(role: "user", content: summaryPrompt(transcript: transcript))
            ],
            temperature: 0.2
        )
        request.httpBody = try JSONEncoder().encode(payload)

        let (data, httpResponse) = try await send(request)
        try throwIfHTTPError(data: data, response: httpResponse)

        let decoder = JSONDecoder()
        if let decoded = try? decoder.decode(ChatResponse.self, from: data),
           let content = decoded.choices.first?.message?.content?.trimmingCharacters(in: .whitespacesAndNewlines),
           !content.isEmpty {
            return content
        }

        if let decoded = try? decoder.decode(TextCompletionResponse.self, from: data),
           let content = decoded.choices.first?.text?.trimmingCharacters(in: .whitespacesAndNewlines),
           !content.isEmpty {
            return content
        }

        throw LLMSummarizerError.missingContent
    }

    private func summarizeWithGemini(transcript: String, config: AppConfig, model: String) async throws -> String {
        let apiKey = config.llmAPIKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !apiKey.isEmpty else { throw LLMSummarizerError.missingAPIKey }

        guard let url = geminiURL(baseURL: config.llmBaseURL, model: model, apiKey: apiKey) else {
            throw LLMSummarizerError.invalidRequest
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let payload = GeminiRequest(
            contents: [.init(parts: [.init(text: summaryPrompt(transcript: transcript))])],
            generationConfig: .init(temperature: 0.2)
        )
        request.httpBody = try JSONEncoder().encode(payload)

        let (data, httpResponse) = try await send(request)
        try throwIfHTTPError(data: data, response: httpResponse)

        let decoder = JSONDecoder()
        if let decoded = try? decoder.decode(GeminiResponse.self, from: data),
           let content = decoded.candidates?.first?.content?.parts?.compactMap({ $0.text }).joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines),
           !content.isEmpty {
            return content
        }

        throw LLMSummarizerError.missingContent
    }

    private func summaryPrompt(transcript: String) -> String {
        """
        # ROLE
        You are a high-speed executive scribe. Your goal is to transform a messy monologue into a "Log-Brief"—a document optimized for ultra-fast reading using hierarchical fragments.

        # TASK
        Analyze the transcript and reorganize it into logical "Briefing Blocks."

        # FORMATTING & STYLE RULES
        1. **Telegraphic Fragments**: ABSOLUTELY NO full sentences. Strip out "I," "me," "my," "the speaker," and "I think."
        2. **Subject-Action Structure**: Start lines with verbs or direct nouns (e.g., "Sold position" or "Root cause").
        3. **Hierarchical Nesting**:
            - Top Level: Bold header (Main Theme).
            - Level 1: Primary action or observation.
            - Level 2: Sub-bullet explaining the "Why," the evidence, or the detail.
        4. **Logic Synthesis**: Convert anecdotes into clinical conclusions. (e.g., Turn a story about school grades into "Historical performance indicator").
        5. **Bold Key Terms**: Highlight entities, numbers, and core strategic concepts.
        6. **No "Filler" Prose**: Do not use introductory paragraphs or transition sentences.

        # STRUCTURE
        - # [Thematic Title]
        - [Date]
        - ### [Briefing Header]
        - [Primary Point]
            - [Supporting detail/Reasoning]
            - [Supporting detail/Reasoning]

        TRANSCRIPT:
        \(transcript)
        """
    }

    private func chatCompletionsURL(from baseURL: String, provider: LLMProvider) -> URL? {
        let trimmedBase = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        let base: String
        switch provider {
        case .openAI:
            base = trimmedBase.isEmpty ? LLMProvider.openAI.defaultBaseURL : trimmedBase
        case .ollama:
            base = trimmedBase.isEmpty ? LLMProvider.ollama.defaultBaseURL : trimmedBase
        case .openAICompatible:
            base = trimmedBase
        case .gemini:
            return nil
        }

        guard !base.isEmpty else { return nil }
        return URL(string: base + (base.hasSuffix("/") ? "chat/completions" : "/chat/completions"))
    }

    private func geminiURL(baseURL: String, model: String, apiKey: String) -> URL? {
        let trimmedBase = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        let base = trimmedBase.isEmpty ? LLMProvider.gemini.defaultBaseURL : trimmedBase
        let pathBase = base.hasSuffix("/") ? String(base.dropLast()) : base
        let rawURL = pathBase + "/models/\(model):generateContent"

        guard var components = URLComponents(string: rawURL) else { return nil }
        components.queryItems = [URLQueryItem(name: "key", value: apiKey)]
        return components.url
    }

    private func requiresAPIKey(for provider: LLMProvider, url: URL) -> Bool {
        switch provider {
        case .ollama:
            return false
        case .openAI:
            return true
        case .gemini:
            return true
        case .openAICompatible:
            guard let host = url.host?.lowercased() else { return true }
            return host != "localhost" && host != "127.0.0.1"
        }
    }

    private func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw LLMSummarizerError.badResponse
        }
        return (data, httpResponse)
    }

    private func throwIfHTTPError(data: Data, response: HTTPURLResponse) throws {
        guard (200...299).contains(response.statusCode) else {
            let decoder = JSONDecoder()
            if let apiError = try? decoder.decode(APIErrorEnvelope.self, from: data),
               let message = apiError.error?.message,
               !message.isEmpty {
                throw LLMSummarizerError.httpError(response.statusCode, message)
            }
            let bodyText = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "Unknown error"
            throw LLMSummarizerError.httpError(response.statusCode, bodyText)
        }
    }
}

private struct ChatRequest: Codable {
    struct Message: Codable {
        let role: String
        let content: String
    }

    let model: String
    let messages: [Message]
    let temperature: Double
}

private struct ChatResponse: Codable {
    struct Choice: Codable {
        struct Message: Codable {
            let role: String?
            let content: String?
        }

        let message: Message?
    }

    let choices: [Choice]
}

private struct TextCompletionResponse: Codable {
    struct Choice: Codable {
        let text: String?
    }

    let choices: [Choice]
}

private struct GeminiRequest: Codable {
    struct Content: Codable {
        struct Part: Codable {
            let text: String
        }

        let parts: [Part]
    }

    struct GenerationConfig: Codable {
        let temperature: Double
    }

    let contents: [Content]
    let generationConfig: GenerationConfig
}

private struct GeminiResponse: Codable {
    struct Candidate: Codable {
        struct Content: Codable {
            struct Part: Codable {
                let text: String?
            }

            let parts: [Part]?
        }

        let content: Content?
    }

    let candidates: [Candidate]?
}

private struct APIErrorEnvelope: Codable {
    struct APIError: Codable {
        let message: String?
        let type: String?
        let code: String?
    }

    let error: APIError?
}
