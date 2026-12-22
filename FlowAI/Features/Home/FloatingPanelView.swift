import AVFoundation
import SwiftUI

struct FloatingPanelView: View {
    static let size = CGSize(width: 320, height: 200)

    let microphone: MicrophonePermission
    let dictation: DictationController

    var body: some View {
        VStack(spacing: 10) {
            Text("FlowAI")
                .font(.largeTitle)
            microphoneStatus
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 20)
        .frame(width: Self.size.width, height: Self.size.height)
    }

    @ViewBuilder
    private var microphoneStatus: some View {
        switch microphone.status {
        case .authorized:
            dictationStatus
        case .notDetermined:
            explanation("FlowAI needs your microphone for voice typing and voice chat.")
            Button("Allow Microphone") {
                Task { await microphone.request() }
            }
            .disabled(microphone.isRequesting)
        case .denied:
            explanation("Microphone access is off. Turn it on in System Settings → Privacy & Security → Microphone.")
            Button("Open System Settings") {
                microphone.openSettings()
            }
        case .restricted:
            explanation("Microphone access is restricted on this Mac, so FlowAI cannot use it.")
        @unknown default:
            explanation("Microphone status is unknown.")
        }
    }

    @ViewBuilder
    private var dictationStatus: some View {
        switch dictation.phase {
        case .idle:
            explanation(dictation.message ?? "Ready. Press ⌃⇧Space to dictate.")
            transcriptText
            Button("Start Dictation") {
                dictation.start()
            }
        case .recording:
            Label("Recording…", systemImage: "mic.fill")
                .foregroundStyle(.red)
            HStack {
                Button("Stop") {
                    Task { await dictation.finish() }
                }
                Button("Cancel") {
                    dictation.cancel()
                }
            }
        case .paused:
            explanation("Paused")
            HStack {
                Button("Resume") {
                    dictation.resume()
                }
                Button("Stop") {
                    Task { await dictation.finish() }
                }
                Button("Cancel") {
                    dictation.cancel()
                }
            }
        case .transcribing, .inserting:
            ProgressView()
                .controlSize(.small)
            explanation(dictation.phase == .transcribing ? "Transcribing…" : "Inserting…")
            transcriptText
            Button("Cancel") {
                dictation.cancel()
            }
        }
    }

    @ViewBuilder
    private var transcriptText: some View {
        if let transcript = dictation.transcript {
            Text(transcript)
                .lineLimit(3)
                .truncationMode(.head)
                .fixedSize(horizontal: false, vertical: false)
        }
    }

    private func explanation(_ text: String) -> some View {
        Text(text)
            .foregroundStyle(.secondary)
    }
}
