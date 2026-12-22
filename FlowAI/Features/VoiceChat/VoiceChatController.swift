import Observation

/// What the voice side is doing.
enum VoicePhase: Equatable {
    case idle
    case listening
    case transcribing
    /// Waiting for, or receiving, a reply that is not being spoken.
    case responding
    case speaking
}

/// The conversation with the assistant, by text or by turn-based voice.
@MainActor
@Observable
final class VoiceChatController {
    private(set) var messages: [ChatMessage]
    /// The question being answered and the reply so far.
    private(set) var pending: (question: String, reply: String)?
    private(set) var errorMessage: String?
    private(set) var hasAPIKey: Bool
    var draft = ""
    private(set) var isListening = false
    private(set) var isTranscribing = false
    private(set) var isSpeaking = false

    var phase: VoicePhase {
        if isListening { .listening }
        else if isTranscribing { .transcribing }
        else if isSpeaking { .speaking }
        else if pending != nil { .responding }
        else { .idle }
    }

    /// `false` while something else, such as dictation, is using the microphone.
    @ObservationIgnored var canListen: () -> Bool = { true }

    @ObservationIgnored private let client: any AIClient
    @ObservationIgnored private let keys: any APIKeyStore
    @ObservationIgnored private let store: ConversationStore
    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private let audio: AudioCaptureService
    @ObservationIgnored private let recognizer: any SpeechRecognizer
    @ObservationIgnored private let speaker: any SpeechOutput
    @ObservationIgnored private var chunker = SentenceChunker()
    /// Whether the reply now arriving should be read aloud.
    @ObservationIgnored private var speaksReply = false
    /// Changes whenever a recording is abandoned, so its transcript is dropped.
    @ObservationIgnored private var voiceSession = 0
    @ObservationIgnored private var limitTask: Task<Void, Never>?

    init(
        client: any AIClient,
        keys: any APIKeyStore,
        store: ConversationStore,
        audio: AudioCaptureService,
        recognizer: any SpeechRecognizer,
        speaker: any SpeechOutput
    ) {
        self.audio = audio
        self.recognizer = recognizer
        self.speaker = speaker
        self.client = client
        self.keys = keys
        self.store = store
        messages = store.load()
        hasAPIKey = keys.load() != nil
        speaker.onSpeakingChange = { [weak self] in self?.isSpeaking = $0 }
        audio.onInterruption = { [weak self] in
            Task { await self?.finishListening() }
        }
    }

    // MARK: Voice

    /// Opens the microphone for one turn, cutting off any reply in progress first.
    func startListening() {
        guard !isListening, !isTranscribing, hasAPIKey else { return }
        guard canListen() else {
            errorMessage = "Finish dictation first."
            return
        }
        // Silence FlowAI before recording, so it never hears itself.
        cancel()
        errorMessage = nil
        audio.start()
        if let error = audio.lastError {
            errorMessage = switch error {
            case .noPermission: "Allow microphone access first, from the FlowAI panel."
            case .noInputDevice: "No microphone found."
            case .engineFailed: "Could not start recording."
            }
            return
        }
        voiceSession += 1
        isListening = true
        recognizer.prepare()
        limitTask = Task { [weak self, seconds = audio.maximumSeconds] in
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled else { return }
            await self?.finishListening()
        }
    }

    /// Ends the turn: transcribes, sends, and speaks the reply.
    func finishListening() async {
        guard isListening else { return }
        limitTask?.cancel()
        isListening = false
        let session = voiceSession
        let samples = audio.stop()
        guard !Transcript.isSilent(samples) else {
            errorMessage = "No speech heard."
            return
        }

        isTranscribing = true
        var text = ""
        var problem: String?
        do {
            text = try await recognizer.transcribe(samples)
            if text.isEmpty { problem = "No speech heard." }
        } catch {
            let missing = error as? SpeechRecognitionError == .modelMissing
            problem = missing ? "Speech model not installed." : "Transcription failed."
        }
        guard session == voiceSession else { return }
        isTranscribing = false
        if let problem {
            errorMessage = problem
        } else {
            submit(text, spoken: true)
        }
    }

    /// Silences speech at once. The reply keeps arriving as text.
    func stopSpeaking() {
        speaksReply = false
        chunker = SentenceChunker()
        speaker.stop()
    }

    /// Closes the microphone, discarding what it heard, and stops speaking.
    func stopVoice() {
        voiceSession += 1
        limitTask?.cancel()
        if isListening { audio.cancel() }
        isListening = false
        isTranscribing = false
        stopSpeaking()
    }

    // MARK: Text

    func saveAPIKey(_ key: String) {
        let key = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { return }
        hasAPIKey = keys.save(key)
        errorMessage = hasAPIKey ? nil : "Could not save the key to your Keychain."
    }

    func removeAPIKey() {
        cancel()
        if keys.save(nil) {
            hasAPIKey = false
        }
    }

    /// Sends the draft. The returned task finishes when the reply does.
    @discardableResult
    func send() -> Task<Void, Never>? {
        let question = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard pending == nil, !question.isEmpty else { return nil }
        stopVoice()
        return submit(question, spoken: false)
    }

    @discardableResult
    private func submit(_ question: String, spoken: Bool) -> Task<Void, Never>? {
        guard pending == nil else { return nil }
        guard let key = keys.load() else {
            hasAPIKey = false
            return nil
        }
        if draft.trimmingCharacters(in: .whitespacesAndNewlines) == question {
            draft = ""
        }
        errorMessage = nil
        speaksReply = spoken
        chunker = SentenceChunker()
        pending = (question, "")
        let history = messages + [ChatMessage(role: .user, text: question)]

        task = Task { [client] in
            var failure: AIError?
            do {
                for try await piece in client.reply(to: history, apiKey: key) {
                    guard !Task.isCancelled else { break }
                    pending?.reply += piece
                    if speaksReply {
                        chunker.add(piece).forEach(speaker.speak)
                    }
                }
            } catch {
                failure = error as? AIError ?? .network
            }
            // `cancel` has already taken care of the pending turn.
            guard !Task.isCancelled else { return }
            finish(failure)
        }
        return task
    }

    /// Stops the reply and any speech, keeping whatever text has arrived.
    func cancel() {
        stopVoice()
        task?.cancel()
        task = nil
        finish(nil)
    }

    func newConversation() {
        cancel()
        store.clear()
        messages = []
        errorMessage = nil
    }

    private func finish(_ failure: AIError?) {
        guard let (question, reply) = pending else { return }
        pending = nil
        if failure == nil || failure == .truncated {
            if speaksReply {
                chunker.finish().forEach(speaker.speak)
            }
        } else {
            // A refused or broken reply is discarded, so stop reading it.
            stopSpeaking()
        }
        speaksReply = false
        let keepReply = !reply.isEmpty && (failure == nil || failure == .truncated)
        if keepReply {
            let turn = [ChatMessage(role: .user, text: question), ChatMessage(role: .assistant, text: reply)]
            messages += turn
            if !store.append(turn) {
                errorMessage = "This conversation could not be saved."
            }
        } else if draft.isEmpty {
            // Give the question back so it can be sent again.
            draft = question
        }
        if let failure {
            errorMessage = Self.describe(failure)
        }
    }

    static func describe(_ error: AIError) -> String {
        switch error {
        case .missingKey: "Add your API key first."
        case .invalidKey: "The API key was rejected."
        case .rateLimited: "Rate or spend limit reached. Try again later."
        case .overloaded: "Claude is busy. Try again in a moment."
        case .service(let message): "Claude returned an error: \(message)"
        case .network: "Could not reach Claude. Check your connection."
        case .interrupted: "The reply was cut off. Try again."
        case .refused: "Claude declined to answer that."
        case .truncated: "The reply reached the length limit."
        }
    }
}
