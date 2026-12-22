import Foundation
import Testing
@testable import FlowAI

private struct FakeClient: AIClient {
    var pieces: [String] = ["Hi ", "there"]
    var failure: AIError?

    func reply(to messages: [ChatMessage], apiKey: String) -> AsyncThrowingStream<String, any Error> {
        AsyncThrowingStream { continuation in
            pieces.forEach { continuation.yield($0) }
            continuation.finish(throwing: failure)
        }
    }
}

/// Records what would have been said instead of making sound.
@MainActor
private final class FakeSpeaker: SpeechOutput {
    var onSpeakingChange: (Bool) -> Void = { _ in }
    private(set) var spoken: [String] = []
    private(set) var stops = 0

    func speak(_ text: String) {
        spoken.append(text)
        onSpeakingChange(true)
    }

    func stop() {
        stops += 1
        onSpeakingChange(false)
    }
}

private struct FakeRecognizer: SpeechRecognizer {
    var result: Result<String, SpeechRecognitionError> = .success("What time is it?")

    func transcribe(_ samples: [Float]) async throws -> String {
        try result.get()
    }
}

/// Keeps tests away from the real Keychain.
private final class MemoryKeys: APIKeyStore {
    var key: String?
    init(_ key: String?) { self.key = key }
    func load() -> String? { key }
    func save(_ new: String?) -> Bool {
        key = new
        return true
    }
}

@MainActor
struct VoiceChatControllerTests {
    private let store = ConversationStore(url: nil)
    private let speaker = FakeSpeaker()
    private let input = AudioCaptureServiceTests.FakeInput()

    private func makeChat(
        _ client: FakeClient = FakeClient(),
        key: String? = "k",
        recognizer: FakeRecognizer = FakeRecognizer()
    ) -> VoiceChatController {
        VoiceChatController(
            client: client,
            keys: MemoryKeys(key),
            store: store,
            audio: AudioCaptureService(input: input, isAuthorized: { true }),
            recognizer: recognizer,
            speaker: speaker
        )
    }

    /// Records one turn and waits for the reply.
    private func speakTurn(_ chat: VoiceChatController) async {
        chat.startListening()
        input.send?([0.5])
        await chat.finishListening()
        while chat.pending != nil {
            await Task.yield()
        }
    }

    @Test func voiceTurnIsSentAndSpoken() async {
        let chat = makeChat(FakeClient(pieces: ["It is noon. ", "Anything ", "else?"]))
        await speakTurn(chat)

        #expect(chat.messages.map(\.text) == ["What time is it?", "It is noon. Anything else?"])
        #expect(speaker.spoken == ["It is noon.", "Anything else?"])
        #expect(chat.phase == .speaking)
        #expect(!input.isRunning)
    }

    @Test func typedMessagesAreNotSpoken() async {
        let chat = makeChat()
        chat.draft = "Hello"
        await chat.send()?.value

        #expect(speaker.spoken.isEmpty)
    }

    @Test func listeningSilencesSpeechFirst() async {
        let chat = makeChat()
        await speakTurn(chat)
        #expect(chat.phase == .speaking)
        let stops = speaker.stops

        chat.startListening()

        #expect(speaker.stops > stops)
        #expect(chat.phase == .listening)
        chat.stopVoice()
        #expect(chat.phase == .idle)
        #expect(!input.isRunning)
    }

    @Test func doesNotListenDuringDictation() {
        let chat = makeChat()
        chat.canListen = { false }
        chat.startListening()

        #expect(!chat.isListening)
        #expect(!input.isRunning)
    }

    @Test func failedReplyStopsSpeech() async {
        let chat = makeChat(FakeClient(pieces: ["Partial. "], failure: .refused))
        await speakTurn(chat)

        #expect(chat.messages.isEmpty)
        #expect(chat.phase == .idle)
    }

    @Test func transcriptionErrorSendsNothing() async {
        let chat = makeChat(recognizer: FakeRecognizer(result: .failure(.transcriptionFailed)))
        await speakTurn(chat)

        #expect(chat.messages.isEmpty)
        #expect(chat.errorMessage == "Transcription failed.")
        #expect(speaker.spoken.isEmpty)
    }

    @Test func sendsAndSavesATurn() async {
        let chat = makeChat()
        chat.draft = " Hello "
        await chat.send()?.value

        let turn = [ChatMessage(role: .user, text: "Hello"), ChatMessage(role: .assistant, text: "Hi there")]
        #expect(chat.messages == turn)
        #expect(chat.draft.isEmpty)
        #expect(store.load() == turn)
        #expect(makeChat().messages == turn)
    }

    @Test(arguments: [AIError.refused, .network, .interrupted])
    func failureDiscardsThePartialReply(failure: AIError) async {
        let chat = makeChat(FakeClient(failure: failure))
        chat.draft = "Hello"
        await chat.send()?.value

        #expect(chat.messages.isEmpty)
        #expect(chat.draft == "Hello")
        #expect(chat.errorMessage == VoiceChatController.describe(failure))
    }

    @Test func needsAKey() {
        let chat = makeChat(key: nil)
        chat.draft = "Hello"

        #expect(chat.send() == nil)
        #expect(!chat.hasAPIKey)

        chat.saveAPIKey("  new  ")
        #expect(chat.hasAPIKey)
    }

    @Test func newConversationClearsSavedMessages() async {
        let chat = makeChat()
        chat.draft = "Hello"
        await chat.send()?.value
        chat.newConversation()

        #expect(chat.messages.isEmpty)
        #expect(store.load().isEmpty)
    }
}
