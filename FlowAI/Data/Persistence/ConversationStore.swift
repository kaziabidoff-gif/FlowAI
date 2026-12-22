import Foundation
import SwiftData

@Model
final class StoredMessage {
    var order: Int
    var role: String
    var text: String

    init(order: Int, role: String, text: String) {
        self.order = order
        self.role = role
        self.text = text
    }
}

/// The current conversation, saved with SwiftData.
@MainActor
final class ConversationStore {
    private let container: ModelContainer?
    private var context: ModelContext? { container?.mainContext }

    /// `nil` keeps the conversation in memory only.
    init(url: URL?) {
        let configuration: ModelConfiguration
        if let url {
            try? FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(), withIntermediateDirectories: true
            )
            configuration = ModelConfiguration(url: url)
        } else {
            configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        }
        // If the store cannot be opened, chat still works but nothing is saved.
        container = try? ModelContainer(for: StoredMessage.self, configurations: configuration)
    }

    static var defaultURL: URL {
        URL.applicationSupportDirectory.appending(path: "FlowAI/Conversations.store")
    }

    func load() -> [ChatMessage] {
        let request = FetchDescriptor<StoredMessage>(sortBy: [SortDescriptor(\.order)])
        let stored = (try? context?.fetch(request)) ?? []
        return stored.compactMap { item in
            ChatMessage.Role(rawValue: item.role).map { ChatMessage(role: $0, text: item.text) }
        }
    }

    /// Returns whether the messages were saved.
    func append(_ messages: [ChatMessage]) -> Bool {
        guard let context else { return false }
        let start = (try? context.fetchCount(FetchDescriptor<StoredMessage>())) ?? 0
        for (offset, message) in messages.enumerated() {
            context.insert(StoredMessage(order: start + offset, role: message.role.rawValue, text: message.text))
        }
        return (try? context.save()) != nil
    }

    func clear() {
        try? context?.delete(model: StoredMessage.self)
        try? context?.save()
    }
}
