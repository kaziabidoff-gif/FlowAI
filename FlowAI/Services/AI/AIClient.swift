/// One turn of a conversation.
struct ChatMessage: Equatable, Sendable {
    enum Role: String, Sendable {
        case user
        case assistant
    }

    let role: Role
    let text: String
}

enum AIError: Error, Equatable {
    case missingKey
    case invalidKey
    case rateLimited
    case overloaded
    /// Any other error the service reported, with its message.
    case service(String)
    case network
    /// The stream ended before the reply was complete.
    case interrupted
    /// The model declined; any text already received must be discarded.
    case refused
    /// The reply hit the length limit. What arrived is valid.
    case truncated
}

/// Streams a reply as pieces of text. Voice chat depends on this, not on a provider.
protocol AIClient: Sendable {
    func reply(to messages: [ChatMessage], apiKey: String) -> AsyncThrowingStream<String, any Error>
}
