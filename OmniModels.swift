//
//  OmniAI.swift
//  Multi-provider engine with OpenAI Responses API migration.
//  - OpenAI: /v1/responses (input, max_output_tokens, semantic streaming)
//  - DeepSeek & OpenRouter providers: Chat Completions-compatible + SSE
//

import Foundation
import Combine

enum OmniAI {

    // MARK: - API Keys (inject securely in production)
    private static let openAIKey: String = "OPENAI_APIKEY"        // OpenAI
    private static let deepSeekKey: String = "DEEPSEEK_APIKEY"        // DeepSeek
    private static let openRouterKey: String = "OPENROUTER_APIKEY"      // OpenRouter

    // Optional OpenRouter headers
    private static let openRouterReferer: String = ""  // e.g. "https://yourapp.example"
    private static let openRouterTitle: String   = ""  // e.g. "Your App Name"

    // MARK: - UI state
    @MainActor final class State: ObservableObject { @Published var isWriting = false }
    static var state: State { MainActor.assumeIsolated { _state } }
    @MainActor private static let _state = State()

    // MARK: - Models
    enum OpenAIModel: String {
        case gpt5 = "gpt-5"
        case gpt5Mini = "gpt-5-mini"
        case gpt5Nano = "gpt-5-nano"
        case gpt41 = "gpt-4.1"
        case gpt41Mini = "gpt-4.1-mini"
        case gpt41Nano = "gpt-4.1-nano"
        case gpt4o = "gpt-4o"
    }

    enum DeepSeekModel: String {
        case chat = "deepseek-chat"
        case reasoner = "deepseek-reasoner"
    }

    enum GoogleModel: String {
        case gemini25Pro = "google/gemini-2.5-pro"
        case gemini25Flash = "google/gemini-2.5-flash"
        case gemini20Flash = "google/gemini-2.0-flash-001"
        case gemini20FlashLite = "google/gemini-2.0-flash-lite-001"
    }

    enum AnthropicModel: String {
        case claude4Opus = "anthropic/claude-4-opus"
        case claude4Sonnet = "anthropic/claude-4-sonnet"
        case claude35Haiku = "anthropic/claude-3.5-haiku"
        case claude37Sonnet = "anthropic/claude-3.7-sonnet"
        case claude3Opus = "anthropic/claude-3-opus"
    }

    enum XAIModel: String {
        case grok4 = "x-ai/grok-4"
        case grok3 = "x-ai/grok-3"
        case grok3Mini = "x-ai/grok-3-mini"
    }

    enum PerplexityModel: String {
        case sonarReasoningPro = "perplexity/sonar-reasoning-pro"
        case sonarReasoning    = "perplexity/sonar-reasoning"
        case sonarPro          = "perplexity/sonar-pro"
        case sonar             = "perplexity/sonar"
    }

    enum LlamaModel: String {
        case llama4Maverick     = "meta-llama/llama-4-maverick"
        case llama4Scout        = "meta-llama/llama-4-scout"
        case llama33_70BInstruct = "meta-llama/llama-3.3-70b-instruct"
        case llama32_3BInstruct  = "meta-llama/llama-3.2-3b-instruct"
    }

    enum QwenModel: String {
        case qwen25Max     = "qwen/qwen-max"
        case qwen3_32B     = "qwen/qwen3-32b"
        case qwen3_235BA22B = "qwen/qwen3-235b-a22b"
        case qwen3_30BA3B   = "qwen/qwen3-30b-a3b"
    }

    enum AppleIntelligenceModel: String {
        case foundation = "apple-intelligence/foundation"
    }

    // MARK: - Providers
    enum Provider: Hashable, CustomStringConvertible {
        case openAI(OpenAIModel)
        case deepSeek(DeepSeekModel)
        case google(GoogleModel)
        case anthropic(AnthropicModel)
        case xai(XAIModel)
        case perplexity(PerplexityModel)
        case llama(LlamaModel)
        case qwen(QwenModel)
        case appleIntelligence(AppleIntelligenceModel)

        var description: String {
            switch self {
            case .openAI(let m):     return "OpenAI(\(m.rawValue))"
            case .deepSeek(let m):   return "DeepSeek(\(m.rawValue))"
            case .google(let m):     return "OpenRouter-Google(\(m.rawValue))"
            case .anthropic(let m):  return "OpenRouter-Anthropic(\(m.rawValue))"
            case .xai(let m):        return "OpenRouter-XAI(\(m.rawValue))"
            case .perplexity(let m): return "OpenRouter-Perplexity(\(m.rawValue))"
            case .llama(let m):      return "OpenRouter-Llama(\(m.rawValue))"
            case .qwen(let m):       return "OpenRouter-Qwen(\(m.rawValue))"
            case .appleIntelligence(let m): return "AppleIntelligence(\(m.rawValue))"
            }
        }

        func endpoint(stream: Bool) -> URL {
            switch self {
            case .openAI:
                // ✅ Responses API
                return URL(string: "https://api.openai.com/v1/responses")! //  [oai_citation:0‡OpenAI Platform](https://platform.openai.com/docs/api-reference/responses?utm_source=chatgpt.com)
            case .deepSeek:
                return URL(string: "https://api.deepseek.com/v1/chat/completions")! //  [oai_citation:1‡api-docs.deepseek.com](https://api-docs.deepseek.com/api/create-chat-completion?utm_source=chatgpt.com)
            case .google, .anthropic, .xai, .perplexity, .llama, .qwen:
                return URL(string: "https://openrouter.ai/api/v1/chat/completions")! //  [oai_citation:2‡OpenRouter](https://openrouter.ai/docs/api-reference/chat-completion?utm_source=chatgpt.com)
            case .appleIntelligence:
                return URL(string: "https://api.apple.com/intelligence/v1/chat/completions")!
            }
        }

        var modelName: String {
            let name: String
            switch self {
            case .openAI(let m):     name = m.rawValue
            case .deepSeek(let m):   name = m.rawValue
            case .google(let m):     name = m.rawValue
            case .anthropic(let m):  name = m.rawValue
            case .xai(let m):        name = m.rawValue
            case .perplexity(let m): name = m.rawValue
            case .llama(let m):      name = m.rawValue
            case .qwen(let m):       name = m.rawValue
            case .appleIntelligence(let m): name = m.rawValue
            }
            if name.isEmpty {
                // DEBUG: Warn if modelName is empty
                print("WARNING: Provider \(self) has empty modelName!")
            }
            return name
        }

        var authHeader: (field: String, value: String)? {
            switch self {
            case .openAI:     return ("Authorization", "Bearer \(OmniAI.openAIKey)")
            case .deepSeek:   return ("Authorization", "Bearer \(OmniAI.deepSeekKey)")
            case .google, .anthropic, .xai, .perplexity, .llama, .qwen:
                return ("Authorization", "Bearer \(OmniAI.openRouterKey)")
            case .appleIntelligence:
                return ("Authorization", "Bearer")
            }
        }

        var refererHeader: (field: String, value: String)? {
            switch self {
            case .google, .anthropic, .xai, .perplexity, .llama, 
                    .qwen where !OmniAI.openRouterReferer.isEmpty:
                return ("HTTP-Referer", OmniAI.openRouterReferer)
            default:
                return nil
            }
        }

        var xTitleHeader: (field: String, value: String)? {
            switch self {
            case .google, .anthropic, .xai, .perplexity, .llama, 
                    .qwen where !OmniAI.openRouterTitle.isEmpty:
                return ("X-Title", OmniAI.openRouterTitle)
            default:
                return nil
            }
        }
    }

    // MARK: - Public convenience: OpenAI
    static func OpenAIBatch(
        prompt: String,
        model: OpenAIModel = .gpt5,
        maxTokens: Int? = 1024,
        fallbackProviders: [Provider]? = nil,
        instructions: String? = nil,
        previousResponseID: String? = nil
    ) async throws -> String {
        try await request(
            prompt: prompt,
            provider: .openAI(model),
            stream: false,
            maxTokens: maxTokens,
            fallbackProviders: fallbackProviders,
            instructions: instructions,
            previousResponseID: previousResponseID
        )
    }

    static func OpenAIStreaming(
        prompt: String,
        model: OpenAIModel = .gpt5,
        maxTokens: Int? = 1024,
        fallbackProviders: [Provider]? = nil,
        instructions: String? = nil,
        previousResponseID: String? = nil,
        onUpdate: @escaping (String) -> Void = { _ in }
    ) async throws -> String {
        try await request(
            prompt: prompt,
            provider: .openAI(model),
            stream: true,
            maxTokens: maxTokens,
            fallbackProviders: fallbackProviders,
            instructions: instructions,
            previousResponseID: previousResponseID,
            onUpdate: onUpdate
        )
    }

    // MARK: - Public convenience: DeepSeek
    static func DeepSeekBatch(
        prompt: String,
        model: DeepSeekModel = .chat,
        maxTokens: Int? = 1024,
        fallbackProviders: [Provider]? = nil
    ) async throws -> String {
        try await request(prompt: prompt, provider: .deepSeek(model), stream: false, maxTokens: maxTokens, fallbackProviders: fallbackProviders)
    }

    static func DeepSeekStreaming(
        prompt: String,
        model: DeepSeekModel = .chat,
        maxTokens: Int? = 1024,
        fallbackProviders: [Provider]? = nil,
        onUpdate: @escaping (String) -> Void = { _ in }
    ) async throws -> String {
        try await request(prompt: prompt, provider: .deepSeek(model), stream: true, maxTokens: maxTokens, fallbackProviders: fallbackProviders, onUpdate: onUpdate)
    }

    // MARK: - Public convenience: OpenRouter-backed providers
    static func OpenRouterBatch(
        prompt: String,
        provider: Provider, // must be one of google/anthropic/xai/perplexity/llama/qwen
        maxTokens: Int? = 1024,
        fallbackProviders: [Provider]? = nil
    ) async throws -> String {
        try await request(prompt: prompt, provider: provider, stream: false, maxTokens: maxTokens, fallbackProviders: fallbackProviders)
    }

    static func OpenRouterStreaming(
        prompt: String,
        provider: Provider,
        maxTokens: Int? = 1024,
        fallbackProviders: [Provider]? = nil,
        onUpdate: @escaping (String) -> Void = { _ in }
    ) async throws -> String {
        try await request(prompt: prompt, provider: provider, stream: true, maxTokens: maxTokens, fallbackProviders: fallbackProviders, onUpdate: onUpdate)
    }

    // MARK: - Public convenience: Apple Intelligence (placeholder)
    static func AppleIntelligenceBatch(
        prompt: String,
        model: AppleIntelligenceModel = .foundation,
        maxTokens: Int? = 1024,
        fallbackProviders: [Provider]? = nil
    ) async throws -> String {
        try await request(prompt: prompt, provider: .appleIntelligence(model), stream: false, maxTokens: maxTokens, fallbackProviders: fallbackProviders)
    }

    static func AppleIntelligenceStreaming(
        prompt: String,
        model: AppleIntelligenceModel = .foundation,
        maxTokens: Int? = 1024,
        fallbackProviders: [Provider]? = nil,
        onUpdate: @escaping (String) -> Void = { _ in }
    ) async throws -> String {
        try await request(prompt: prompt, provider: .appleIntelligence(model), stream: true, maxTokens: maxTokens, fallbackProviders: fallbackProviders, onUpdate: onUpdate)
    }

    // MARK: - Core engine
    @discardableResult
    private static func request(
        prompt: String,
        provider: Provider,
        stream: Bool,
        maxTokens: Int? = 1024,
        fallbackProviders: [Provider]? = nil,
        instructions: String? = nil,
        previousResponseID: String? = nil,
        onUpdate: @escaping (String) -> Void = { _ in }
    ) async throws -> String {
        await MainActor.run { state.isWriting = true }
        defer { Task { @MainActor in state.isWriting = false } }

        do {
            let url = provider.endpoint(stream: stream)
            var req = URLRequest(url: url)
            req.httpMethod = "POST"
            req.timeoutInterval = 60
            req.addHeader("Content-Type", "application/json")
            if stream { req.addHeader("Accept", "text/event-stream") } // SSE
            if let (f, v) = provider.authHeader { req.addHeader(f, v) }
            if let (f, v) = provider.refererHeader { req.addHeader(f, v) }
            if let (f, v) = provider.xTitleHeader { req.addHeader(f, v) }

            // Build body
            let body: [String: Any]
            switch provider {
            case .openAI:
                // ✅ Responses API: input + max_output_tokens (+ optional instructions / previous_response_id)
                var obj: [String: Any] = [
                    "model": provider.modelName,
                    "input": prompt,
                    "stream": stream
                ]
                if let t = maxTokens { obj["max_output_tokens"] = t }       //  [oai_citation:3‡OpenAI Platform](https://platform.openai.com/docs/api-reference/responses?utm_source=chatgpt.com)
                if let instr = instructions, !instr.isEmpty { obj["instructions"] = instr }
                if let prev = previousResponseID, !prev.isEmpty { obj["previous_response_id"] = prev } //  [oai_citation:4‡OpenAI Cookbook](https://cookbook.openai.com/examples/responses_api/responses_example?utm_source=chatgpt.com) [oai_citation:5‡OpenAI Platform](https://platform.openai.com/docs/api-reference/introduction?utm_source=chatgpt.com)
                body = obj

            case .deepSeek, .google, .anthropic, .xai, .perplexity, .llama, .qwen, .appleIntelligence:
                // Chat Completions-shaped providers
                var obj: [String: Any] = [
                    "model": provider.modelName,
                    "messages": [["role": "user", "content": prompt]]
                ]
                if let t = maxTokens { obj["max_tokens"] = t }
                if stream { obj["stream"] = true }
                // Removed adding "user" field for OpenRouter-backed providers as per instruction
                body = obj
            }

            // DEBUG: Prepare JSON for printing with redacted sensitive info
            let debugBody = body
            // Redact authorization token for debug print
            var debugHeaders = [String: String]()
            req.allHTTPHeaderFields?.forEach { key, value in
                if key.lowercased() == "authorization" {
                    debugHeaders[key] = "Bearer <redacted>"
                } else {
                    debugHeaders[key] = value
                }
            }
            do {
                let jsonData = try JSONSerialization.data(withJSONObject: debugBody, options: [.prettyPrinted])
                if let jsonString = String(data: jsonData, encoding: .utf8) {
                    // DEBUG: Print outgoing request details
                    print("DEBUG: Sending request to URL: \(url.absoluteString)")
                    print("DEBUG: Request headers: \(debugHeaders)")
                    print("DEBUG: Request body: \(jsonString)")
                }
            } catch {
                print("DEBUG: Failed to serialize request body for debug: \(error)")
            }

            req.httpBody = try JSONSerialization.data(withJSONObject: body)

            // Streaming vs non-streaming
            if stream {
                return try await streamText(req: req, provider: provider, onUpdate: onUpdate)
            } else {
                return try await fetchText(req: req, provider: provider)
            }

        } catch let error as URLError {
            if let fallbacks = fallbackProviders, !fallbacks.isEmpty,
               [URLError.notConnectedToInternet, .networkConnectionLost, .cannotConnectToHost, .badServerResponse].contains(error.code) {
                let next = fallbacks.first!
                let rest = Array(fallbacks.dropFirst())
                return try await request(
                    prompt: prompt,
                    provider: next,
                    stream: stream,
                    maxTokens: maxTokens,
                    fallbackProviders: rest,
                    instructions: instructions,
                    previousResponseID: previousResponseID,
                    onUpdate: onUpdate
                )
            }
            throw error
        } catch {
            throw error
        }
    }

    // MARK: - Streaming (SSE)
    private static func streamText(
        req: URLRequest,
        provider: Provider,
        onUpdate: @escaping (String) -> Void
    ) async throws -> String {
        let (bytes, rsp) = try await URLSession.shared.bytes(for: req)
        guard let http = rsp as? HTTPURLResponse, http.statusCode == 200 else {
            let (data, response) = try await URLSession.shared.data(for: req)
            let status = (response as? HTTPURLResponse)?.statusCode ?? -1
            throw decodeHTTPError(data, status: status, provider: provider)
        }

        var full = ""
        for try await rawLine in bytes.lines {
            guard rawLine.hasPrefix("data: ") else { continue }
            let payload = rawLine.dropFirst(6)
            if payload == "[DONE]" { break }

            guard let data = payload.data(using: .utf8),
                  let event = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { continue }

            switch provider {
            case .openAI:
                // Responses API semantic events (delta/completed/error)
                if let type = event["type"] as? String {
                    switch type {
                    case "response.output_text.delta", "response.text.delta":
                        if let delta = event["delta"] as? String { // primary text stream
                            full += delta
                            onUpdate(delta)
                        }
                    case "response.error":
                        let err = (event["error"] as? [String: Any]) ?? [:]
                        let code = err["code"] as? String
                        let msg  = (err["message"] as? String) ?? "Streaming error"
                        throw OpenAIHTTPError(status: 200, code: code, message: msg) //  [oai_citation:6‡openai.github.io](https://openai.github.io/openai-agents-python/streaming/?utm_source=chatgpt.com) [oai_citation:7‡v03.api.js.langchain.com](https://v03.api.js.langchain.com/interfaces/_langchain_openai.OpenAIClient.Responses.ResponseTextDeltaEvent-1.html?utm_source=chatgpt.com)
                    case "response.completed":
                        break
                    default:
                        break
                    }
                }

            case .deepSeek, .google, .anthropic, .xai, .perplexity, .llama, .qwen, .appleIntelligence:
                // Chat Completions SSE (OpenRouter & DeepSeek): choices[].delta.content
                if let choices = event["choices"] as? [[String: Any]],
                   let delta = (choices.first?["delta"] as? [String: Any])?["content"] as? String {
                    full += delta
                    onUpdate(delta)
                }
            }
        }
        return full
    }

    // MARK: - Non-streaming
    private static func fetchText(req: URLRequest, provider: Provider) async throws -> String {
        let (data, response) = try await URLSession.shared.data(for: req)
        if let http = response as? HTTPURLResponse, http.statusCode != 200 {
            throw decodeHTTPError(data, status: http.statusCode, provider: provider)
        }
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw URLError(.badServerResponse)
        }

        switch provider {
        case .openAI:
            // Prefer `output_text`; else walk `output[].content[].text`
            if let text = obj["output_text"] as? String, !text.isEmpty { return text }
            if let output = obj["output"] as? [[String: Any]] {
                for item in output where (item["type"] as? String) == "message" {
                    if let content = item["content"] as? [[String: Any]],
                       let t = content.first(where: { ($0["type"] as? String) == "output_text" })?["text"] as? String {
                        return t
                    }
                }
            }
            throw URLError(.badServerResponse) //  [oai_citation:8‡OpenAI Platform](https://platform.openai.com/docs/api-reference/responses?utm_source=chatgpt.com)

        case .deepSeek, .google, .anthropic, .xai, .perplexity, .llama, .qwen, .appleIntelligence:
            if let txt = ((obj["choices"] as? [[String: Any]])?.first?["message"] as? [String: Any])?["content"] as? String {
                return txt
            }
            throw URLError(.badServerResponse)
        }
    }

    // MARK: - Error decoding
    struct OpenAIHTTPError: LocalizedError {
        let status: Int
        let code: String?
        let message: String
        var errorDescription: String? { "[\(status)] \(code ?? "unknown"): \(message)" }
    }

    private static func decodeHTTPError(_ data: Data, status: Int, provider: Provider) -> Error {
        // All providers often return {"error": {...}}; OpenRouter documents a normalized shape.  [oai_citation:9‡OpenRouter](https://openrouter.ai/docs/api-reference/overview?utm_source=chatgpt.com)
        if let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let e = obj["error"] as? [String: Any] {
            let code = (e["code"] as? String) ?? (e["type"] as? String)
            let msg  = (e["message"] as? String) ?? "Unknown error"
            // DEBUG: Print decoded error body for troubleshooting
            print("DEBUG: Decoded HTTP error for provider \(provider): \(e)")
            return OpenAIHTTPError(status: status, code: code, message: msg)
        }
        let raw = String(data: data, encoding: .utf8) ?? "Bad server response"
        // DEBUG: Print raw error response
        print("DEBUG: Raw HTTP error response for provider \(provider): \(raw)")
        return OpenAIHTTPError(status: status, code: nil, message: raw)
    }
}

// MARK: - Tiny header helper
private extension URLRequest {
    mutating func addHeader(_ field: String, _ value: String) {
        setValue(value, forHTTPHeaderField: field)
    }
}
