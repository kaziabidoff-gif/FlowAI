/// Decides where recorded speech can be cut, so each stretch is transcribed exactly once.
struct SpeechSegmenter {
    enum Decision: Equatable {
        case wait
        /// The first `count` samples are silence and can be dropped.
        case skip(Int)
        /// Transcribe the first `count` samples. `midSpeech` means there was no pause to cut at.
        case cut(Int, midSpeech: Bool)
    }

    var sampleRate = 16_000
    var pause = 0.6
    var minimumSpeech = 0.3
    var maximumLength = 5.0

    /// 30 ms.
    private var frame: Int { sampleRate * 3 / 100 }

    /// `samples` is everything not yet transcribed.
    func decide(_ samples: [Float]) -> Decision {
        let levels = stride(from: 0, to: samples.count - frame + 1, by: frame).map { start in
            var sum: Float = 0
            for sample in samples[start..<start + frame] { sum += sample * sample }
            return (sum / Float(frame)).squareRoot()
        }
        // Relative to the loudest part, so quiet microphones still work.
        let threshold = max(0.006, (levels.max() ?? 0) * 0.1)
        let voiced = levels.indices.filter { levels[$0] >= threshold }
        let seconds = { (frames: Int) in Double(frames * frame) / Double(sampleRate) }

        guard let lastVoiced = voiced.last else {
            // Keep the last half second, in case a word is just starting.
            return Double(samples.count) >= 2 * Double(sampleRate)
                ? .skip(samples.count - sampleRate / 2) : .wait
        }
        if seconds(voiced.count) >= minimumSpeech, seconds(levels.count - 1 - lastVoiced) >= pause {
            // Leave a little silence on both sides of the cut.
            let end = lastVoiced + 1 + Int(pause / 2 * Double(sampleRate)) / frame
            return .cut(end * frame, midSpeech: false)
        }
        if seconds(levels.count) >= maximumLength {
            let recent = Int(2.5 * Double(sampleRate)) / frame
            let quietest = levels.indices.suffix(recent).min { levels[$0] < levels[$1] }!
            return .cut(quietest * frame + frame / 2, midSpeech: true)
        }
        return .wait
    }
}
