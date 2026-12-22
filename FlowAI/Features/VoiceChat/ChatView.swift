import SwiftUI

struct ChatView: View {
    static let windowID = "chat"

    @Bindable var chat: VoiceChatController
    @State private var keyEntry = ""

    var body: some View {
        VStack(spacing: 0) {
            if chat.hasAPIKey {
                conversation
                Divider()
                voiceStatus
                composer
            } else {
                keySetup
            }
            if let error = chat.errorMessage {
                Text(error)
                    .foregroundStyle(.red)
                    .padding(8)
            }
        }
        .frame(minWidth: 420, minHeight: 360)
        // Closing the window must not leave the microphone open or speech playing.
        .onDisappear {
            chat.stopVoice()
            // Hand focus back, or dictation would still see FlowAI as the frontmost app.
            NSApplication.shared.hide(nil)
        }
        .toolbar {
            Button("New Conversation") { chat.newConversation() }
            if chat.hasAPIKey {
                Button("Remove API Key") { chat.removeAPIKey() }
            }
        }
    }

    private var conversation: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                ForEach(Array(chat.messages.enumerated()), id: \.offset) { _, message in
                    bubble(message.role == .user ? "You" : "Claude", message.text)
                }
                if let pending = chat.pending {
                    bubble("You", pending.question)
                    bubble("Claude", pending.reply.isEmpty ? "Thinking…" : pending.reply)
                }
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .defaultScrollAnchor(.bottom)
    }

    private func bubble(_ speaker: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(speaker).font(.caption).foregroundStyle(.secondary)
            Text(text).textSelection(.enabled)
        }
    }

    @ViewBuilder
    private var voiceStatus: some View {
        let status: (String, String)? = switch chat.phase {
        case .idle: nil
        case .listening: ("Listening… press the microphone when you finish", "mic.fill")
        case .transcribing: ("Transcribing…", "waveform")
        case .responding: ("Claude is replying…", "ellipsis")
        case .speaking: ("Speaking…", "speaker.wave.2.fill")
        }
        if let (text, symbol) = status {
            HStack {
                Label(text, systemImage: symbol)
                    .foregroundStyle(chat.phase == .listening ? .red : .secondary)
                Spacer()
                if chat.phase == .listening || chat.phase == .transcribing {
                    Button("Cancel") { chat.stopVoice() }
                }
                if chat.phase == .speaking {
                    Button("Stop Speaking") { chat.stopSpeaking() }
                }
            }
            .padding([.horizontal, .top])
        }
    }

    private var composer: some View {
        HStack {
            Button {
                if chat.isListening {
                    Task { await chat.finishListening() }
                } else {
                    chat.startListening()
                }
            } label: {
                Image(systemName: chat.isListening ? "stop.circle.fill" : "mic.circle.fill")
                    .font(.title2)
                    .foregroundStyle(chat.isListening ? .red : .accentColor)
            }
            .buttonStyle(.plain)
            .disabled(chat.isTranscribing)
            .help(chat.isListening ? "Send what you said" : "Speak to Claude")
            .accessibilityLabel(chat.isListening ? "Finish speaking" : "Speak to Claude")
            TextField("Message Claude", text: $chat.draft, axis: .vertical)
                .lineLimit(1...5)
                .onSubmit { chat.send() }
            if chat.pending == nil {
                Button("Send") { chat.send() }
                    .disabled(chat.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            } else {
                Button("Stop") { chat.cancel() }
            }
        }
        .padding()
    }

    private var keySetup: some View {
        VStack(spacing: 12) {
            Text("Enter your Anthropic API key. It is stored in your Keychain.")
                .multilineTextAlignment(.center)
            SecureField("API key", text: $keyEntry)
                .onSubmit(saveKey)
            Button("Save Key", action: saveKey)
        }
        .padding(30)
        .frame(maxHeight: .infinity)
    }

    private func saveKey() {
        chat.saveAPIKey(keyEntry)
        keyEntry = ""
    }
}
