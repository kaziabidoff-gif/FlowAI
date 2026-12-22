import AVFoundation
import Testing
@testable import FlowAI

@MainActor
struct AudioCaptureServiceTests {
    @MainActor
    final class FakeInput: MicrophoneInput {
        var failure: AudioCaptureError?
        private(set) var isRunning = false
        private(set) var send: (@Sendable ([Float]) -> Void)?
        private(set) var interrupt: (@MainActor () -> Void)?

        func start(
            onSamples: @escaping @Sendable ([Float]) -> Void,
            onInterruption: @escaping @MainActor () -> Void
        ) throws(AudioCaptureError) {
            if let failure { throw failure }
            isRunning = true
            send = onSamples
            interrupt = onInterruption
        }

        func stop() { isRunning = false }
    }

    private let input = FakeInput()

    private func makeService(authorized: Bool = true) -> AudioCaptureService {
        AudioCaptureService(input: input, isAuthorized: { authorized }, maximumSeconds: 1)
    }

    @Test func collectsSamplesUpToTheLimit() {
        let service = makeService()
        service.start()
        input.send?([0.5, 0.25])
        input.send?(Array(repeating: 0, count: 20_000))

        let samples = service.stop()

        #expect(samples.count == 16_000)
        #expect(samples.prefix(2) == [0.5, 0.25])
        #expect(!service.isRecording)
        #expect(!input.isRunning)
        #expect(service.stop().isEmpty)
    }

    @Test func doesNotStartWithoutPermission() {
        let service = makeService(authorized: false)
        service.start()

        #expect(!service.isRecording)
        #expect(!input.isRunning)
        #expect(service.lastError == .noPermission)
    }

    @Test func reportsAStartFailure() {
        input.failure = .noInputDevice
        let service = makeService()
        service.start()

        #expect(!service.isRecording)
        #expect(service.lastError == .noInputDevice)
    }

    @Test func interruptionStopsButKeepsSamples() {
        let service = makeService()
        service.start()
        input.send?([1])
        input.interrupt?()

        #expect(service.wasInterrupted)
        #expect(!service.isRecording)
        #expect(service.stop() == [1])
    }

    @Test func cancelDiscardsSamples() {
        let service = makeService()
        service.start()
        input.send?([1])
        service.cancel()

        #expect(service.stop().isEmpty)
    }
}

struct AudioSampleConverterTests {
    @Test func convertsStereo48kToMono16k() throws {
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 48_000, channels: 2))
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 4_800))
        buffer.frameLength = 4_800
        for channel in 0..<2 {
            for frame in 0..<4_800 {
                buffer.floatChannelData?[channel][frame] = 0.5
            }
        }
        let converter = try #require(AudioSampleConverter(inputFormat: format))

        // Ten buffers make one second. The resampler holds back up to ~15 ms internally.
        let samples = (0..<10).flatMap { _ in converter.convert(buffer) }

        #expect(abs(samples.count - 16_000) < 300)
        #expect(abs(samples[8_000] - 0.5) < 0.01)
    }
}
