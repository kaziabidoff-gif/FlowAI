import AVFoundation

/// Reads text aloud. Voice chat depends on this, not on a particular voice engine.
@MainActor
protocol SpeechOutput: AnyObject {
    var onSpeakingChange: (Bool) -> Void { get set }
    /// Adds to the queue of things to say.
    func speak(_ text: String)
    /// Silences immediately and empties the queue.
    func stop()
}

@MainActor
final class SystemSpeechOutput: NSObject, SpeechOutput, AVSpeechSynthesizerDelegate {
    var onSpeakingChange: (Bool) -> Void = { _ in }

    private let synthesizer = AVSpeechSynthesizer()
    /// Tracked by identity so late callbacks for stopped speech are ignored.
    private var queued: Set<ObjectIdentifier> = []

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    func speak(_ text: String) {
        let utterance = AVSpeechUtterance(string: text)
        queued.insert(ObjectIdentifier(utterance))
        onSpeakingChange(true)
        synthesizer.speak(utterance)
    }

    func stop() {
        synthesizer.stopSpeaking(at: .immediate)
        queued = []
        onSpeakingChange(false)
    }

    private func ended(_ id: ObjectIdentifier) {
        if queued.remove(id) != nil, queued.isEmpty {
            onSpeakingChange(false)
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        let id = ObjectIdentifier(utterance)
        Task { @MainActor in ended(id) }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        let id = ObjectIdentifier(utterance)
        Task { @MainActor in ended(id) }
    }
}

/// Cuts a streaming reply into sentences, so speech can start before the reply ends.
struct SentenceChunker {
    private var buffer = ""

    mutating func add(_ piece: String) -> [String] {
        buffer += piece
        var sentences: [String] = []
        // A sentence ends at punctuation followed by space ("3.5" does not), or at a new line.
        while let match = buffer.firstMatch(of: /[.!?।]\s|\n/) {
            sentences.append(String(buffer[..<match.range.upperBound]))
            buffer.removeSubrange(..<match.range.upperBound)
        }
        return sentences.compactMap(Self.speakable)
    }

    mutating func finish() -> [String] {
        defer { buffer = "" }
        return [buffer].compactMap(Self.speakable)
    }

    /// Drops formatting marks that would be read out. `nil` if nothing is left.
    private static func speakable(_ text: String) -> String? {
        let cleaned = text.replacing(/[*#`_]/, with: "").trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? nil : cleaned
    }
}
