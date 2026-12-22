import Foundation

/// Anthropic's Messages API over HTTPS with server-sent events. Swift has no official SDK.
struct ClaudeClient: AIClient {
    static let model = "claude-opus-5-6"

    private static let endpoint = URL(string: "https://api.anthropic.com/v1/messages")!
    private static let systemPrompt = """
        You are FlowAI, a voice-first assistant on the user's Mac. Your replies may be read \
        aloud, so answer conversationally and keep formatting light.
        """

    var session: URLSession = .shared

    func reply(to messages: [ChatMessage], apiKey: String) -> AsyncThrowingStream<String, any Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    try await stream(messages, apiKey: apiKey) { continuation.yield($0) }
                    continuation.finish()
                } catch is URLError {
                    continuation.finish(throwing: AIError.network)
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    static func request(for messages: [ChatMessage], apiKey: String) throws -> URLRequest {
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.timeoutInterval = 600
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue("2026-10-21", forHTTPHeaderField: "anthropic-version")
        request.setValue("server-side-fallback-2026-07-01", forHTTPHeaderField: "anthropic-beta")
        let body: [String: Any] = [
            "model": model,
            "max_tokens": 64_000,
            "stream": true,
            "system": systemPrompt,
            "output_config": ["effort": "medium"],
            // If safety checks decline a request, the API retries it on a suitable model.
            "fallbacks": "default",
            "cache_control": ["type": "ephemeral"],
            "messages": messages.map { ["role": $0.role.rawValue, "content": $0.text] },
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        return request
    }

    private func stream(
        _ messages: [ChatMessage],
        apiKey: String,
        onText: (String) -> Void
    ) async throws {
        let (bytes, response) = try await session.bytes(for: Self.request(for: messages, apiKey: apiKey))
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard status == 200 else {
            var body = ""
            for try await line in bytes.lines {
                body += line
            }
            throw Self.error(status: status, body: body)
        }

        var stopReason: String?
        for try await line in bytes.lines {
            // Every event's data is one line of JSON that names its own type.
            guard line.hasPrefix("data:"),
                  let event = try? JSONDecoder().decode(Event.self, from: Data(line.dropFirst(5).utf8))
            else { continue }

            switch event.type {
            case "content_block_delta":
                if event.delta?.type == "text_delta", let text = event.delta?.text {
                    onText(text)
                }
            case "message_delta":
                stopReason = event.delta?.stopReason ?? stopReason
            case "error":
                throw Self.error(type: event.error?.type, message: event.error?.message)
            case "message_stop":
                if stopReason == "refusal" { throw AIError.refused }
                if stopReason == "max_tokens" { throw AIError.truncated }
                return
            default:
                break
            }
        }
        try Task.checkCancellation()
        throw AIError.interrupted
    }

    private static func error(status: Int, body: String) -> AIError {
        let detail = (try? JSONDecoder().decode(Event.self, from: Data(body.utf8)))?.error
        if status == 401 { return .invalidKey }
        return error(type: detail?.type, message: detail?.message ?? "HTTP \(status)")
    }

    private static func error(type: String?, message: String?) -> AIError {
        switch type {
        case "authentication_error": .invalidKey
        case "rate_limit_error": .rateLimited
        case "overloaded_error": .overloaded
        default: .service(message ?? "Unknown error")
        }
    }

    private struct Event: Decodable {
        struct Delta: Decodable {
            let type: String?
            let text: String?
            let stopReason: String?

            enum CodingKeys: String, CodingKey {
                case type, text
                case stopReason = "stop_reason"
            }
        }

        struct Detail: Decodable {
            let type: String?
            let message: String?
        }

        let type: String
        let delta: Delta?
        let error: Detail?
    }
}
