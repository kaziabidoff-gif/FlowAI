import AppKit
import Testing
@testable import FlowAI

@MainActor
struct DictationControllerTests {
    /// Waits until told to answer, so tests can act while transcription is running.
    private final class FakeRecognizer: SpeechRecognizer, @unchecked Sendable {
        var result: Result<String, SpeechRecognitionError> = .success("hello")
        var duringTranscription: @MainActor () -> Void = {}

        func transcribe(_ samples: [Float]) async throws -> String {
            await duringTranscription()
            return try result.get()
        }
    }

    /// Fake microphone, recogniser, clipboard and focus: nothing real is recorded or typed.
    @MainActor
    private final class Fixture {
        let input = AudioCaptureServiceTests.FakeInput()
        let recognizer = FakeRecognizer()
        let clipboard = TextInsertionServiceTests.Fixture()
        /// Where the simulated cursor is.
        var cursor: FocusState? = FocusState(pid: 100, element: "editor", kind: .text)
        var shown = 0

        lazy var controller: DictationController = {
            var focus = FocusEnvironment()
            focus.current = { self.cursor }
            focus.settleDelay = .zero
            let controller = DictationController(
                audio: AudioCaptureService(input: input, isAuthorized: { true }),
                recognizer: recognizer,
                insertion: clipboard.makeService(),
                focus: focus,
                shortcuts: { VoiceShortcuts("code 4 = Our office is at 12 Example Road.") },
                // Tests call `step` themselves.
                stepInterval: .seconds(3600)
            )
            controller.onStart = { self.shown += 1 }
            return controller
        }()

        /// A second of speech followed by a pause long enough to cut at.
        func say(_ text: String) async {
            recognizer.result = .success(text)
            input.send?(Array(repeating: 0.3, count: 16_000) + Array(repeating: 0, count: 14_400))
            await controller.step()
        }

        func move(to element: String, pid: pid_t = 100, kind: FocusState.Kind = .text) {
            cursor = FocusState(pid: pid, element: element, kind: kind)
        }

        func record(_ samples: [Float] = [0.5]) {
            controller.toggle()
            input.send?(samples)
        }
    }

    @Test func recordsTranscribesAndInserts() async {
        let fixture = Fixture()
        fixture.record()
        #expect(fixture.controller.phase == .recording)
        #expect(fixture.shown == 1)

        await fixture.controller.finish()

        #expect(fixture.clipboard.pastedStrings == ["hello"])
        #expect(fixture.controller.phase == .idle)
        #expect(fixture.controller.message == "Inserted.")
        #expect(!fixture.input.isRunning)
    }

    @Test func insertsEachStretchOnceWhileRecording() async {
        let fixture = Fixture()
        fixture.clipboard.copy("earlier")
        fixture.controller.toggle()

        await fixture.say("First sentence.")
        #expect(fixture.clipboard.pastedStrings == ["First sentence."])
        #expect(fixture.controller.phase == .recording)
        await fixture.say("Second one.")
        await fixture.controller.finish()

        #expect(fixture.clipboard.pastedStrings == ["First sentence.", " Second one."])
        #expect(fixture.clipboard.clipboard == "earlier")
        #expect(fixture.controller.transcript == "First sentence. Second one.")
        #expect(fixture.controller.message == "Inserted.")
    }

    @Test func followsTheCursorBetweenFieldsAndApps() async {
        let fixture = Fixture()
        fixture.controller.toggle()

        await fixture.say("One.")
        fixture.move(to: "second paragraph")
        await fixture.say("Two.")
        fixture.move(to: "browser", pid: 200)
        await fixture.say("Three.")
        await fixture.controller.finish()

        // No leading space in a new place when the app does not reveal what precedes the cursor.
        #expect(fixture.clipboard.pastedStrings == ["One.", "Two.", "Three."])
        #expect(fixture.input.isRunning == false)
    }

    @Test(arguments: [FocusState.Kind.notText, .secure])
    func holdsTextUntilThereIsAPlaceToType(kind: FocusState.Kind) async {
        let fixture = Fixture()
        fixture.controller.toggle()
        fixture.move(to: "elsewhere", kind: kind)

        await fixture.say("One.")
        await fixture.say("Two.")
        #expect(fixture.clipboard.pastedStrings.isEmpty)
        #expect(fixture.controller.isHolding)

        fixture.move(to: "editor")
        await fixture.controller.step()
        await fixture.controller.step()
        #expect(fixture.clipboard.pastedStrings == ["One. Two."])
        #expect(!fixture.controller.isHolding)
    }

    @Test func holdsTextWhileFlowAIHasFocusThenCopiesIt() async {
        let fixture = Fixture()
        fixture.controller.toggle()
        fixture.cursor = nil

        await fixture.say("One.")
        await fixture.controller.finish()

        #expect(fixture.clipboard.pastedStrings.isEmpty)
        #expect(fixture.clipboard.clipboard == "One.")
    }

    @Test func anUnreadPasteIsTriedAgainOnlySomewhereElse() async {
        let fixture = Fixture()
        fixture.clipboard.copy("earlier")
        fixture.controller.toggle()
        fixture.clipboard.appReadsClipboard = false

        await fixture.say("One.")
        fixture.clipboard.appReadsClipboard = true
        await fixture.controller.step()
        #expect(fixture.clipboard.pastedStrings.isEmpty)
        #expect(fixture.clipboard.clipboard == "earlier")

        fixture.move(to: "another field")
        await fixture.controller.step()
        #expect(fixture.clipboard.pastedStrings == ["One."])
    }

    @Test func addsASpaceWhenTheAppSaysOneIsNeeded() async {
        let fixture = Fixture()
        fixture.cursor?.needsSpace = true
        fixture.controller.toggle()
        await fixture.say("One.")

        #expect(fixture.clipboard.pastedStrings == [" One."])
    }

    @Test func pauseClosesTheMicrophoneAndKeepsTheSession() async {
        let fixture = Fixture()
        fixture.controller.toggle()
        fixture.input.send?(Array(repeating: 0.3, count: 16_000))
        fixture.recognizer.result = .success("Before.")

        fixture.controller.pause()
        #expect(fixture.controller.phase == .paused)
        #expect(!fixture.input.isRunning)
        // What was said before the pause is inserted while paused.
        await fixture.controller.step()
        #expect(fixture.clipboard.pastedStrings == ["Before."])

        fixture.controller.resume()
        #expect(fixture.input.isRunning)
        await fixture.say("After.")
        await fixture.controller.finish()
        #expect(fixture.controller.transcript == "Before. After.")
        #expect(fixture.controller.phase == .idle)
    }

    @Test(arguments: [true, false])
    func shortcutStopsAndCancelDiscardsWhilePaused(cancel: Bool) async {
        let fixture = Fixture()
        fixture.record()
        fixture.controller.pause()

        if cancel {
            fixture.controller.cancel()
        } else {
            await fixture.controller.finish()
        }

        #expect(fixture.controller.phase == .idle)
        #expect(fixture.clipboard.pastedStrings == (cancel ? [] : ["hello"]))
    }

    @Test func reportsRealInputLevels() {
        let fixture = Fixture()
        fixture.record(Array(repeating: 0, count: 800) + Array(repeating: 0.5, count: 800))

        #expect(fixture.controller.inputLevels(bars: 3) == [0, 0, 0.5])
    }

    @Test func expandsASpokenCode() async {
        let fixture = Fixture()
        fixture.controller.toggle()
        await fixture.say("Visit us. Code four.")

        #expect(fixture.clipboard.pastedStrings == ["Visit us. Our office is at 12 Example Road."])
    }

    @Test func failedPieceIsRedoneWhenRecordingStops() async {
        let fixture = Fixture()
        fixture.controller.toggle()
        fixture.recognizer.result = .failure(.transcriptionFailed)
        fixture.input.send?(Array(repeating: 0.3, count: 16_000) + Array(repeating: 0, count: 14_400))
        await fixture.controller.step()

        fixture.recognizer.result = .success("Recovered.")
        await fixture.controller.finish()

        #expect(fixture.clipboard.pastedStrings == ["Recovered."])
    }

    @Test func silenceAndEmptyTextInsertNothing() async {
        let fixture = Fixture()
        fixture.record([0.001])
        await fixture.controller.finish()
        #expect(fixture.controller.message == "No speech heard.")

        fixture.recognizer.result = .success("")
        fixture.record()
        await fixture.controller.finish()
        #expect(fixture.controller.message == "No speech heard.")
        #expect(fixture.clipboard.pastedStrings.isEmpty)
    }

    @Test func cancelWhileRecordingDiscardsIt() async {
        let fixture = Fixture()
        fixture.record()
        fixture.controller.cancel()
        await fixture.controller.finish()

        #expect(fixture.controller.phase == .idle)
        #expect(!fixture.input.isRunning)
        #expect(fixture.clipboard.pastedStrings.isEmpty)
    }

    @Test func cancelWhileTranscribingDropsTheResult() async {
        let fixture = Fixture()
        fixture.record()
        fixture.recognizer.duringTranscription = { fixture.controller.cancel() }

        await fixture.controller.finish()

        #expect(fixture.controller.message == "Cancelled.")
        #expect(fixture.controller.transcript == nil)
        #expect(fixture.clipboard.pastedStrings.isEmpty)
    }

    @Test func reportsAMissingModel() async {
        let fixture = Fixture()
        fixture.recognizer.result = .failure(.modelMissing)
        fixture.record()
        await fixture.controller.finish()

        #expect(fixture.controller.message == "Speech model not installed.")
        #expect(fixture.controller.phase == .idle)
    }

    @Test func reportsARecordingError() {
        let fixture = Fixture()
        fixture.input.failure = .noInputDevice
        fixture.controller.toggle()

        #expect(fixture.controller.phase == .idle)
        #expect(fixture.controller.message == "No microphone found.")
        #expect(fixture.shown == 1)
    }
}
