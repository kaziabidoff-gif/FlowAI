import AVFoundation

enum AudioCaptureError: Error, Equatable {
    case noPermission
    case noInputDevice
    case engineFailed
}

/// A source of 16 kHz mono samples. Tests replace the real microphone.
@MainActor
protocol MicrophoneInput: AnyObject {
    /// `onSamples` is called off the main thread.
    func start(
        onSamples: @escaping @Sendable ([Float]) -> Void,
        onInterruption: @escaping @MainActor () -> Void
    ) throws(AudioCaptureError)

    func stop()
}

/// Microphone capture with `AVAudioEngine`. A new engine per recording picks up the current device.
@MainActor
final class EngineMicrophoneInput: MicrophoneInput {
    private var engine: AVAudioEngine?
    private var observer: (any NSObjectProtocol)?

    func start(
        onSamples: @escaping @Sendable ([Float]) -> Void,
        onInterruption: @escaping @MainActor () -> Void
    ) throws(AudioCaptureError) {
        stop()

        let engine = AVAudioEngine()
        let format = engine.inputNode.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else { throw .noInputDevice }
        guard let converter = AudioSampleConverter(inputFormat: format) else { throw .engineFailed }

        Self.installTap(on: engine.inputNode, format: format, converter: converter, onSamples: onSamples)
        self.engine = engine
        // Posted when the input device is unplugged, switched or reconfigured.
        observer = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange,
            object: engine,
            queue: .main
        ) { _ in
            MainActor.assumeIsolated { onInterruption() }
        }

        do {
            engine.prepare()
            try engine.start()
        } catch {
            stop()
            throw .engineFailed
        }
    }

    func stop() {
        if let observer {
            NotificationCenter.default.removeObserver(observer)
            self.observer = nil
        }
        if let engine {
            engine.inputNode.removeTap(onBus: 0)
            engine.stop()
            self.engine = nil
        }
    }

    /// Nonisolated so the tap block, which runs on an audio thread, is not tied to the main actor.
    private nonisolated static func installTap(
        on node: AVAudioInputNode,
        format: AVAudioFormat,
        converter: AudioSampleConverter,
        onSamples: @escaping @Sendable ([Float]) -> Void
    ) {
        // Only the tap uses the converter from here on.
        nonisolated(unsafe) let converter = converter
        node.installTap(onBus: 0, bufferSize: 4096, format: format) { buffer, _ in
            onSamples(converter.convert(buffer))
        }
    }
}
