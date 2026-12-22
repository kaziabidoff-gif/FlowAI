import Foundation

enum SpeechRecognitionError: Error, Equatable {
    case modelMissing
    case modelFailedToLoad
    case transcriptionFailed
}

struct Recognition: Equatable, Sendable {
    let text: String
    /// The language spoken, if the recogniser reports it.
    var language: String?
}

/// Turns 16 kHz mono audio into text. Workflows depend on this, not on a particular engine.
protocol SpeechRecognizer: Sendable {
    func transcribe(_ samples: [Float]) async throws -> String
    /// For one piece of a longer recording: `prompt` is the text so far, and
    /// `language` fixes what would otherwise be detected.
    func transcribe(_ samples: [Float], prompt: String?, language: String?) async throws -> Recognition
    /// Gets ready ahead of `transcribe`, for example by loading a model.
    func prepare()
}

extension SpeechRecognizer {
    func prepare() {}

    func transcribe(_ samples: [Float], prompt: String?, language: String?) async throws -> Recognition {
        Recognition(text: try await transcribe(samples))
    }
}

enum Transcript {
    /// Recordings this quiet are skipped, because Whisper tends to invent words for silence.
    static func isSilent(_ samples: [Float]) -> Bool {
        !samples.contains { abs($0) >= 0.01 }
    }

    /// Removes Whisper's notes about non-speech, such as "[BLANK_AUDIO]" or "(music)".
    static func clean(_ raw: String) -> String {
        raw.replacing(/\[[^\]]*\]|\([^)]*\)/, with: "")
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
    }
}
