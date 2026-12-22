import AppKit
import SwiftUI

@main
struct FlowAIApp: App {
    @State private var microphone: MicrophonePermission
    @State private var panelController: FloatingPanelController
    @State private var hotKey: GlobalHotKey
    @State private var dictation: DictationController
    @State private var chat: VoiceChatController

    init() {
        let microphone = MicrophonePermission()
        _microphone = State(initialValue: microphone)
        let hotKey = GlobalHotKey(
            shortcut: .load(from: .standard),
            registrar: CarbonHotKeyRegistrar()
        )
        let isAuthorized = {
            microphone.refresh()
            return microphone.status == .authorized
        }
        let audioCapture = AudioCaptureService(input: EngineMicrophoneInput(), isAuthorized: isAuthorized)
        let recognizer = WhisperRecognizer()
        let dictation = DictationController(
            audio: audioCapture,
            recognizer: recognizer,
            insertion: TextInsertionService(),
            shortcuts: { VoiceShortcuts.load() },
            // `defaults write com.kaziabid.FlowAI liveDictation -bool false` inserts only at the end.
            isLive: UserDefaults.standard.object(forKey: "liveDictation") as? Bool ?? true
        )
        _dictation = State(initialValue: dictation)

        // Its own capture, but the same recogniser so the model is loaded once.
        let chat = VoiceChatController(
            client: ClaudeClient(),
            keys: KeychainAPIKeyStore(),
            store: ConversationStore(url: ConversationStore.defaultURL),
            audio: AudioCaptureService(input: EngineMicrophoneInput(), isAuthorized: isAuthorized),
            recognizer: recognizer,
            speaker: SystemSpeechOutput()
        )
        _chat = State(initialValue: chat)
        // Only one of them uses the microphone, and dictation never records FlowAI speaking.
        dictation.willStart = { chat.stopVoice() }
        chat.canListen = { dictation.phase == .idle }

        let panelController = FloatingPanelController(microphone: microphone, dictation: dictation)
        _panelController = State(initialValue: panelController)
        // A small indicator, so dictating never brings up a FlowAI window.
        let indicator = DictationIndicator(dictation: dictation)
        dictation.onStart = { indicator.show() }
        dictation.onEnd = { indicator.finish(needsAttention: $0) }

        hotKey.onPress = { dictation.toggle() }
        hotKey.register()
        _hotKey = State(initialValue: hotKey)
        // Quitting with a model still loaded would crash.
        NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification,
            object: nil,
            queue: .main
        ) { _ in recognizer.unload() }
    }

    var body: some Scene {
        // The icon shows whenever the microphone is in use.
        MenuBarExtra("FlowAI", systemImage: dictation.phase == .recording || chat.isListening ? "mic.fill" : "waveform") {
            MenuBarContent(
                panelController: panelController,
                microphone: microphone,
                hotKey: hotKey,
                dictation: dictation
            )
        }
        .menuBarExtraStyle(.menu)

        // Opened only from the menu, never at launch.
        Window("FlowAI Chat", id: ChatView.windowID) {
            ChatView(chat: chat)
        }
        .defaultLaunchBehavior(.suppressed)
        .restorationBehavior(.disabled)
    }
}
