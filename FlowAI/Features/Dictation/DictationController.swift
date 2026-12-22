import AppKit
import Observation
import OSLog

/// Where the user is typing. Tests replace it.
struct FocusEnvironment {
    var current: () -> FocusState? = { FocusProbe.current() }
    /// Lets a closing menu finish before the final paste.
    var settleDelay: Duration = .milliseconds(200)
}

/// Record, transcribe, insert.
@MainActor
@Observable
final class DictationController {
    enum Phase: Equatable {
        case idle
        case recording
        case paused
        case transcribing
        case inserting
    }

    private(set) var phase = Phase.idle
    /// What happened last, for display while idle.
    private(set) var message: String?
    /// Whether `message` reports something that went wrong.
    private(set) var hasError = false
    /// The transcript so far. Held in memory only.
    private(set) var transcript: String?
    /// A provisional reading of the words still being spoken. Shown, never inserted.
    private(set) var partial = ""

    /// Called before the microphone opens.
    @ObservationIgnored var willStart: () -> Void = {}
    /// Called when recording starts or fails to, so the UI can show itself.
    @ObservationIgnored var onStart: () -> Void = {}
    /// Called when a session is over. `true` if the user needs to read the message.
    @ObservationIgnored var onEnd: (_ needsAttention: Bool) -> Void = { _ in }
    /// Text is waiting for a place to type.
    private(set) var isHolding = false
    /// Shown while recording if the text will not be able to be pasted.
    private(set) var warning: String?
    /// Where a paste went unread. Not retried until focus moves.
    @ObservationIgnored private var refused: Place?
    /// Where text last went, to decide on a space when the app will not say.
    @ObservationIgnored private var lastPlace: Place?
    /// Whether text is inserted while you speak, instead of all at the end.
    var isLive: Bool
    @ObservationIgnored private let segmenter = SpeechSegmenter()
    @ObservationIgnored private let stepInterval: Duration
    @ObservationIgnored private var liveLoop: Task<Void, Never>?
    @ObservationIgnored private var pacer: Task<Void, Never>?
    /// Samples already turned into text or found to be silent.
    @ObservationIgnored private var consumed = 0
    @ObservationIgnored private var previewedCount = 0
    @ObservationIgnored private var language: String?
    /// Transcribed but not yet inserted.
    @ObservationIgnored private var waiting = ""
    @ObservationIgnored private var hasInserted = false
    @ObservationIgnored private let loadShortcuts: () -> VoiceShortcuts
    @ObservationIgnored private var shortcuts = VoiceShortcuts()
    /// A word kept back because the next stretch may complete a code.
    @ObservationIgnored private var held = ""
    /// What was said, before codes were expanded. Hints the recogniser.
    @ObservationIgnored private var spoken = ""
    /// Set after a failure, leaving the rest to be done when recording stops.
    @ObservationIgnored private var transcriptionFailed = false
    @ObservationIgnored private let logger = Logger(subsystem: "com.kaziabid.FlowAI", category: "Dictation")

    @ObservationIgnored private let audio: AudioCaptureService
    @ObservationIgnored private let recognizer: any SpeechRecognizer
    @ObservationIgnored let insertion: TextInsertionService
    @ObservationIgnored private let focus: FocusEnvironment
    /// Changes on every start and cancel, so results from an abandoned session are dropped.
    @ObservationIgnored private var session = 0
    @ObservationIgnored private var limitTask: Task<Void, Never>?

    init(
        audio: AudioCaptureService,
        recognizer: any SpeechRecognizer,
        insertion: TextInsertionService,
        focus: FocusEnvironment = FocusEnvironment(),
        shortcuts: @escaping () -> VoiceShortcuts = { VoiceShortcuts() },
        isLive: Bool = true,
        stepInterval: Duration = .milliseconds(200)
    ) {
        loadShortcuts = shortcuts
        self.isLive = isLive
        self.stepInterval = stepInterval
        self.audio = audio
        self.recognizer = recognizer
        self.insertion = insertion
        self.focus = focus
        audio.onInterruption = { [weak self] in
            Task { await self?.finish(note: "The input device changed.") }
        }
    }

    /// What the global shortcut does.
    func toggle() {
        switch phase {
        case .idle: start()
        case .recording, .paused: Task { await finish() }
        case .transcribing, .inserting: break
        }
    }

    func start() {
        guard phase == .idle else { return }
        session += 1
        message = nil
        hasError = false
        transcript = nil
        partial = ""
        consumed = 0
        previewedCount = 0
        language = nil
        waiting = ""
        hasInserted = false
        transcriptionFailed = false
        refused = nil
        lastPlace = nil
        isHolding = false
        shortcuts = loadShortcuts()
        held = ""
        spoken = ""
        warning = insertion.canPaste ? nil : "No Accessibility access, so the text will only be copied."
        willStart()
        audio.start()
        if let error = audio.lastError {
            message = Self.describe(error)
            hasError = true
        } else {
            phase = .recording
            recognizer.prepare()
            startLimit()
            if isLive {
                liveLoop = Task { await self.runLive(session: self.session) }
            }
        }
        onStart()
        if phase == .idle { onEnd(true) }
    }

    /// Closes the microphone. What was said so far is still transcribed and inserted.
    func pause() {
        guard phase == .recording else { return }
        limitTask?.cancel()
        audio.pause()
        phase = .paused
        message = nil
        partial = ""
    }

    func resume() {
        guard phase == .paused else { return }
        willStart()
        audio.resume()
        if let error = audio.lastError {
            message = Self.describe(error)
        } else {
            message = nil
            phase = .recording
            startLimit()
        }
    }

    /// Recent loudness of the microphone, oldest first.
    func inputLevels(bars: Int) -> [Float] {
        audio.recentLevels(bars: bars)
    }

    /// The limit counts recorded time, so pauses do not use it up.
    private func startLimit() {
        let remaining = Double(audio.maximumSeconds)
            - Double(audio.recordedCount) / AudioSampleConverter.sampleRate
        limitTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(max(0, remaining)))
            guard !Task.isCancelled else { return }
            await self?.finish(note: "Reached the recording limit.")
        }
    }

    private var isCapturing: Bool { phase == .recording || phase == .paused }

    private static func describe(_ error: AudioCaptureError) -> String {
        switch error {
        case .noPermission: "Allow microphone access first."
        case .noInputDevice: "No microphone found."
        case .engineFailed: "Could not start recording."
        }
    }

    // MARK: While recording

    /// One job at a time, so text stays in the order it was spoken.
    private func runLive(session current: Int) async {
        while current == session, isCapturing {
            let pacer = Task { [stepInterval] in _ = try? await Task.sleep(for: stepInterval) }
            self.pacer = pacer
            await pacer.value
            guard current == session, isCapturing else { return }
            await step()
        }
    }

    /// Transcribes and inserts a finished stretch of speech, or else refreshes the preview.
    func step() async {
        guard isCapturing, !transcriptionFailed else { return }
        let current = session
        let samples = audio.samples(from: consumed)
        // While paused nothing more is coming, so all that is left is one finished stretch.
        let decision: SpeechSegmenter.Decision = if phase == .paused {
            samples.isEmpty ? .wait : .cut(samples.count, midSpeech: false)
        } else {
            segmenter.decide(samples)
        }

        switch decision {
        case .skip(let count):
            consumed += count
            previewedCount = 0
            await insertWaiting(session: current)
        case .cut(let count, let midSpeech):
            let segment = Array(samples.prefix(count))
            if !Transcript.isSilent(segment) {
                do {
                    let text = try await recognize(segment)
                    guard current == session else { return }
                    keep(text, midSpeech: midSpeech)
                } catch {
                    // The audio is still there and is transcribed again when recording stops.
                    transcriptionFailed = true
                    partial = ""
                    return
                }
            }
            consumed += count
            previewedCount = 0
            partial = ""
            await insertWaiting(session: current)
        case .wait:
            await insertWaiting(session: current)
            // Preview again after each further 1.5 s.
            guard samples.count - previewedCount >= 24_000, !Transcript.isSilent(samples) else { return }
            previewedCount = samples.count
            let preview = try? await recognizer.transcribe(samples, prompt: transcript, language: language)
            if current == session, phase == .recording {
                partial = preview?.text ?? ""
            }
        }
    }

    private func recognize(_ samples: [Float]) async throws -> String {
        let result = try await recognizer.transcribe(
            samples,
            prompt: spoken.isEmpty ? nil : String(spoken.suffix(200)),
            language: language
        )
        // Short pieces are easy to mistake for another language, so settle on one early.
        if language == nil, !result.text.isEmpty, samples.count >= 32_000 {
            language = result.language
        }
        return result.text
    }

    private func keep(_ text: String, midSpeech: Bool) {
        // Whisper ends every piece with a full stop, even one cut mid-sentence.
        let text = midSpeech ? String(text.reversed().drop { $0 == "." || $0 == "…" }.reversed()) : text
        guard !text.isEmpty else { return }
        spoken += " " + text
        var ready = held.isEmpty ? text : held + " " + text
        held = ""
        if midSpeech {
            (ready, held) = shortcuts.holdingBack(ready)
        }
        append(shortcuts.expand(ready))
    }

    private func append(_ text: String) {
        guard !text.isEmpty else { return }
        let joint = transcript == nil ? "" : " "
        transcript = (transcript ?? "") + joint + text
        waiting += joint + text
    }

    private struct Place: Equatable {
        let pid: pid_t
        let element: AnyHashable?

        init(_ state: FocusState) {
            pid = state.pid
            element = state.element
        }
    }

    /// Focus right now, if text may be pasted there.
    private func destination() -> FocusState? {
        guard let state = focus.current(), state.kind == .text || state.kind == .unknown,
              Place(state) != refused, !insertion.isSecureInputActive
        else { return nil }
        return state
    }

    /// Pastes what is waiting wherever the cursor is now.
    private func insertWaiting(session current: Int) async {
        guard current == session, insertion.canPaste else { return }
        guard !waiting.isEmpty, let state = destination() else {
            if !waiting.isEmpty, !isHolding {
                logger.notice("Holding text: no place to type (role \(self.focus.current()?.role ?? "none", privacy: .public))")
            }
            isHolding = !waiting.isEmpty
            return
        }
        // Taken out before the paste, so it cannot be pasted twice.
        let text = waiting
        waiting = ""
        switch await paste(text, at: state, leaveUnreadText: false, session: current) {
        case .pasted:
            isHolding = false
        case .unconfirmed:
            refused = Place(state)
            waiting = text + waiting
            isHolding = true
        default:
            waiting = text + waiting
        }
    }

    private func paste(
        _ text: String,
        at state: FocusState,
        leaveUnreadText: Bool,
        session current: Int
    ) async -> TextInsertionResult {
        let place = Place(state)
        let trimmed = String(text.drop { $0 == " " })
        let spaced = state.needsSpace ?? (lastPlace == place)
        let result = await insertion.insert(
            spaced ? " " + trimmed : trimmed,
            leaveUnreadText: leaveUnreadText,
            isStillWanted: { current == session && focus.current().map(Place.init) == place }
        )
        // Where and how it went, never what was said.
        logger.notice("Paste into role \(state.role ?? "none", privacy: .public): \(String(describing: result), privacy: .public)")
        if result == .pasted {
            hasInserted = true
            // Some apps replace the focused element after an edit.
            lastPlace = focus.current().map(Place.init) ?? place
        }
        return result
    }

    // MARK: Finishing

    /// Stops recording, then transcribes and inserts whatever is left.
    func finish(note: String? = nil) async {
        guard isCapturing else { return }
        limitTask?.cancel()
        let current = session
        let samples = audio.stop()
        phase = .transcribing
        partial = ""
        // Let a job already running finish, so nothing is lost or reordered.
        pacer?.cancel()
        await liveLoop?.value
        guard current == session else { return }

        let remainder = Array(samples.dropFirst(consumed))
        if !Transcript.isSilent(remainder) {
            do {
                let text = try await recognize(remainder)
                guard current == session else { return }
                keep(text, midSpeech: false)
            } catch {
                guard current == session else { return }
                let missing = error as? SpeechRecognitionError == .modelMissing
                let problem = missing ? "Speech model not installed." : "Transcription failed."
                if waiting.isEmpty {
                    end(problem, note: note, isError: true)
                    return
                }
            }
        }

        // Nothing more is coming to complete a code.
        append(held)
        held = ""

        guard !waiting.isEmpty else {
            end(hasInserted ? "Inserted." : "No speech heard.", note: note, needsAttention: !hasInserted)
            return
        }
        phase = .inserting
        isHolding = false
        try? await Task.sleep(for: focus.settleDelay)
        guard current == session else { return }
        let text = waiting
        let result: TextInsertionResult
        if !insertion.canPaste || insertion.isSecureInputActive {
            // Copies, and says why.
            result = await insertion.insert(text)
        } else if let state = destination() {
            let attempt = await paste(text, at: state, leaveUnreadText: true, session: current)
            result = attempt == .notSent ? insertion.copy(text) : attempt
        } else {
            result = insertion.copy(text)
        }
        guard current == session else { return }
        waiting = ""
        // Outcome only: what was said is never logged.
        logger.notice("Dictation ended: \(String(describing: result), privacy: .public)")
        let partly = hasInserted && result != .pasted ? "Part was inserted; this is about the rest." : nil
        end(
            Self.describe(result),
            note: [note, partly].compactMap(\.self).joined(separator: " ").nilIfEmpty,
            needsAttention: result != .pasted,
            isError: result == .failed
        )
    }

    /// Discards the recording, or the transcript if it has not been inserted yet.
    func cancel() {
        guard phase != .idle else { return }
        session += 1
        limitTask?.cancel()
        audio.cancel()
        transcript = nil
        partial = ""
        waiting = ""
        isHolding = false
        pacer?.cancel()
        phase = .idle
        message = hasInserted ? "Cancelled. Text already inserted stays." : "Cancelled."
        onEnd(false)
    }

    private func end(_ result: String, note: String?, needsAttention: Bool = true, isError: Bool = false) {
        phase = .idle
        hasError = isError
        message = [note, result].compactMap(\.self).joined(separator: " ")
        onEnd(needsAttention)
    }

    private static func describe(_ result: TextInsertionResult) -> String {
        switch result {
        case .pasted: "Inserted."
        case .copiedNeedsAccessibility: "Copied. Press ⌘V. Pasting needs Accessibility access."
        case .unconfirmed: "Couldn't confirm the paste. The text is copied, so press ⌘V."
        case .copiedSecureInput: "Copied. Secure input blocked pasting."
        case .copiedNoTarget: "Copied, not pasted: there was no place to type. Press ⌘V."
        case .notSent: "Copied. Press ⌘V."
        case .failed: "Text insertion failed."
        }
    }
}

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}
