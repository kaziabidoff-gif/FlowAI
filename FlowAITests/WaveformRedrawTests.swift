import AppKit
import Testing
@testable import FlowAI

/// The waveform must redraw as audio arrives, not only when something else changes.
@MainActor
struct WaveformRedrawTests {
    @Test func redrawsAsAudioArrives() async throws {
        let name = "FlowAITests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let input = AudioCaptureServiceTests.FakeInput()
        var focus = FocusEnvironment()
        focus.current = { nil }
        let dictation = DictationController(
            audio: AudioCaptureService(input: input, isAuthorized: { true }),
            recognizer: WhisperRecognizer(modelURL: URL(filePath: "/nonexistent")),
            insertion: TextInsertionServiceTests.Fixture().makeService(),
            focus: focus,
            stepInterval: .seconds(3600)
        )
        let indicator = DictationIndicator(dictation: dictation, defaults: defaults)
        defer {
            dictation.cancel()
            indicator.panel?.orderOut(nil)
        }
        dictation.start()
        indicator.show()

        func picture() async throws -> Data {
            try await Task.sleep(for: .milliseconds(400))
            let view = try #require(indicator.panel?.contentView)
            let image = try #require(view.bitmapImageRepForCachingDisplay(in: view.bounds))
            view.cacheDisplay(in: view.bounds, to: image)
            return try #require(image.representation(using: .png, properties: [:]))
        }

        let silent = try await picture()
        input.send?(Array(repeating: 0.2, count: 16_000))
        let loud = try await picture()

        #expect(silent != loud)
    }
}
