import Observation
import Synchronization

/// Samples collected from the audio thread. Held in memory only, never written to disk.
private final class SampleStore: Sendable {
    private let samples = Mutex<[Float]>([])
    private let limit: Int

    init(limit: Int) {
        self.limit = limit
    }

    func append(_ new: [Float]) {
        samples.withLock { $0.append(contentsOf: new.prefix(max(0, limit - $0.count))) }
    }

    func copy(from start: Int) -> [Float] {
        samples.withLock { start < $0.count ? Array($0[start...]) : [] }
    }

    var count: Int { samples.withLock { $0.count } }

    /// RMS of the newest `bars` windows of `window` samples, oldest first.
    func levels(bars: Int, window: Int) -> [Float] {
        samples.withLock { samples in
            (0..<bars).map { bar in
                let end = samples.count - (bars - 1 - bar) * window
                guard end >= window else { return 0 }
                var sum: Float = 0
                for index in end - window..<end { sum += samples[index] * samples[index] }
                return (sum / Float(window)).squareRoot()
            }
        }
    }

    func take() -> [Float] {
        samples.withLock { samples in
            defer { samples = [] }
            return samples
        }
    }
}

/// Records the microphone into memory, independent of any speech recogniser.
@MainActor
@Observable
final class AudioCaptureService {
    private(set) var isRecording = false
    /// The microphone is closed, but what was recorded is kept.
    private(set) var isPaused = false
    /// The input device changed mid-recording, so capture stopped early.
    private(set) var wasInterrupted = false
    private(set) var lastError: AudioCaptureError?

    @ObservationIgnored var onInterruption: () -> Void = {}
    let maximumSeconds: Int

    @ObservationIgnored private let input: any MicrophoneInput
    @ObservationIgnored private let isAuthorized: () -> Bool
    @ObservationIgnored private let store: SampleStore

    init(
        input: any MicrophoneInput,
        isAuthorized: @escaping () -> Bool,
        maximumSeconds: Int = 300
    ) {
        self.input = input
        self.isAuthorized = isAuthorized
        self.maximumSeconds = maximumSeconds
        store = SampleStore(limit: maximumSeconds * Int(AudioSampleConverter.sampleRate))
    }

    func start() {
        guard !isRecording, !isPaused else { return }
        _ = store.take()
        wasInterrupted = false
        openInput()
    }

    /// Closes the microphone without ending the recording.
    func pause() {
        guard isRecording else { return }
        input.stop()
        isRecording = false
        isPaused = true
    }

    /// Reopens the microphone and carries on. Stays paused if that fails.
    func resume() {
        guard isPaused else { return }
        openInput()
        if isRecording { isPaused = false }
    }

    private func openInput() {
        lastError = nil
        // Starting the engine without permission would prompt or record silence.
        guard isAuthorized() else {
            lastError = .noPermission
            return
        }
        do {
            try input.start(
                onSamples: { [store] in store.append($0) },
                onInterruption: { [weak self] in self?.interrupt() }
            )
            isRecording = true
        } catch {
            lastError = error
        }
    }

    /// What has been recorded from `start` on, while recording continues.
    func samples(from start: Int) -> [Float] {
        store.copy(from: start)
    }

    var recordedCount: Int { store.count }

    /// Loudness of the last moments of real input, for display.
    func recentLevels(bars: Int) -> [Float] {
        store.levels(bars: bars, window: 800)
    }

    /// Stops and returns what was recorded, including anything captured before an interruption.
    func stop() -> [Float] {
        input.stop()
        isRecording = false
        isPaused = false
        return store.take()
    }

    /// Stops and discards the recording.
    func cancel() {
        _ = stop()
        wasInterrupted = false
    }

    private func interrupt() {
        guard isRecording else { return }
        input.stop()
        isRecording = false
        wasInterrupted = true
        onInterruption()
    }
}
