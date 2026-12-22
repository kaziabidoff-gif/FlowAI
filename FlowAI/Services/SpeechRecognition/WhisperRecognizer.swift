import Foundation
import whisper

/// Local transcription with whisper.cpp. The model is loaded on first use and then kept.
///
/// `unload()` must run before the process exits: ggml asserts, and so crashes, if a model
/// is still loaded at that point.
final class WhisperRecognizer: SpeechRecognizer, @unchecked Sendable {
    static let defaultModelURL = URL.applicationSupportDirectory
        .appending(path: "FlowAI/Models/ggml-base.bin")

    private let modelURL: URL
    /// Transcription blocks for seconds, so it runs here. Only this queue touches `context`.
    private let queue = DispatchQueue(label: "com.kaziabid.FlowAI.whisper", qos: .userInitiated)
    private var context: OpaquePointer?

    init(modelURL: URL = WhisperRecognizer.defaultModelURL) {
        self.modelURL = modelURL
    }

    deinit {
        if let context {
            whisper_free(context)
        }
    }

    func transcribe(_ samples: [Float]) async throws -> String {
        try await transcribe(samples, prompt: nil, language: nil).text
    }

    func transcribe(_ samples: [Float], prompt: String?, language: String?) async throws -> Recognition {
        try Task.checkCancellation()
        return try await withCheckedThrowingContinuation { continuation in
            queue.async {
                continuation.resume(with: Result { try self.run(samples, prompt: prompt, language: language) })
            }
        }
    }

    func prepare() {
        // A failure here is reported by the next `transcribe`.
        queue.async { _ = try? self.loadContext() }
    }

    /// Frees the model, waiting for any transcription in progress.
    func unload() {
        queue.sync {
            if let context {
                whisper_free(context)
                self.context = nil
            }
        }
    }

    private func run(_ samples: [Float], prompt: String?, language: String?) throws -> Recognition {
        let context = try loadContext()

        var parameters = whisper_full_default_params(WHISPER_SAMPLING_GREEDY)
        parameters.n_threads = Int32(min(4, ProcessInfo.processInfo.activeProcessorCount))
        parameters.no_timestamps = true
        // Nothing carries over between calls except the prompt given here.
        parameters.no_context = true
        parameters.print_progress = false
        parameters.print_realtime = false
        parameters.print_timestamps = false
        parameters.print_special = false

        // "auto" detects the spoken language.
        let status = (language ?? "auto").withCString { language in
            (prompt ?? "").withCString { prompt in
                parameters.language = language
                parameters.initial_prompt = prompt
                return samples.withUnsafeBufferPointer {
                    whisper_full(context, parameters, $0.baseAddress, Int32($0.count))
                }
            }
        }
        guard status == 0 else { throw SpeechRecognitionError.transcriptionFailed }

        let text = (0..<whisper_full_n_segments(context))
            .compactMap { whisper_full_get_segment_text(context, $0).map { String(cString: $0) } }
            .joined()
        let spoken = whisper_lang_str(whisper_full_lang_id(context)).map { String(cString: $0) }
        return Recognition(text: Transcript.clean(text), language: spoken)
    }

    private func loadContext() throws -> OpaquePointer {
        if let context { return context }
        guard FileManager.default.fileExists(atPath: modelURL.path) else {
            throw SpeechRecognitionError.modelMissing
        }
        guard let loaded = whisper_init_from_file_with_params(modelURL.path, whisper_context_default_params()) else {
            throw SpeechRecognitionError.modelFailedToLoad
        }
        context = loaded
        return loaded
    }
}
