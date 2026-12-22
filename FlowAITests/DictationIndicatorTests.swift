import AppKit
import Testing
@testable import FlowAI

/// Drives the real window, with fake recording behind it.
@MainActor
struct DictationIndicatorTests {
    private final class Recognizer: SpeechRecognizer {
        func transcribe(_ samples: [Float]) async throws -> String {
            String(repeating: "a long sentence that keeps going and wraps onto more lines ", count: 4)
        }
    }

    @Test func keepsTheDraggedSpotThroughUpdatesAndExpanding() async throws {
        let name = "FlowAITests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let screen = try #require(NSScreen.main).visibleFrame
        let chosen = CGPoint(x: screen.minX + 40, y: screen.minY + 60)
        IndicatorPlacement.save(chosen, to: defaults)

        let input = AudioCaptureServiceTests.FakeInput()
        var focus = FocusEnvironment()
        focus.current = { nil }
        focus.settleDelay = .zero
        let dictation = DictationController(
            audio: AudioCaptureService(input: input, isAuthorized: { true }),
            recognizer: Recognizer(),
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
        try await Task.sleep(for: .milliseconds(300))
        let panel = try #require(indicator.panel)
        let before = panel.frame
        #expect(before.origin == chosen)
        #expect(!panel.canBecomeKey)
        #expect(!panel.isKeyWindow)

        input.send?(Array(repeating: 0.3, count: 16_000) + Array(repeating: 0, count: 14_400))
        await dictation.step()
        try await Task.sleep(for: .milliseconds(300))

        // New words scroll inside; they never resize or move the window.
        #expect(panel.frame == before)

        indicator.toggleExpanded()
        try await Task.sleep(for: .milliseconds(500))
        #expect(panel.frame.height == DictationIndicator.height(expanded: true))
        #expect(panel.frame.origin == chosen)

        dictation.pause()
        #expect(panel.frame.origin == chosen)
        indicator.toggleExpanded()
        try await Task.sleep(for: .milliseconds(500))
        #expect(panel.frame == before)
        #expect(!panel.isKeyWindow)

        // A user move is remembered.
        let moved = CGPoint(x: chosen.x + 100, y: chosen.y + 50)
        panel.setFrameOrigin(moved)
        try await Task.sleep(for: .milliseconds(400))
        #expect(IndicatorPlacement.load(from: defaults) == moved)
    }
}
