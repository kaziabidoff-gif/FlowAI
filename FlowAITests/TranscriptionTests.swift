import Foundation
import Testing
@testable import FlowAI

struct TranscriptTests {
    @Test func removesNonSpeechNotes() {
        #expect(Transcript.clean(" [BLANK_AUDIO] Hello  there. (music)") == "Hello there.")
    }

    @Test func missingModelThrows() async {
        let recognizer = WhisperRecognizer(modelURL: URL(filePath: "/nonexistent/model.bin"))
        await #expect(throws: SpeechRecognitionError.modelMissing) {
            try await recognizer.transcribe([0])
        }
    }
}
