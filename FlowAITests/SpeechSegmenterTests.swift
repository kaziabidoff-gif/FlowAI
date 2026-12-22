import Testing
@testable import FlowAI

struct SpeechSegmenterTests {
    private let segmenter = SpeechSegmenter()

    private func speech(_ seconds: Double) -> [Float] { Array(repeating: 0.3, count: Int(seconds * 16_000)) }
    private func quiet(_ seconds: Double) -> [Float] { Array(repeating: 0, count: Int(seconds * 16_000)) }

    @Test func waitsDuringSpeechAndShortPauses() {
        #expect(segmenter.decide(speech(2)) == .wait)
        #expect(segmenter.decide(speech(2) + quiet(0.3)) == .wait)
    }

    @Test func cutsInsideAPause() throws {
        guard case .cut(let count, false) = segmenter.decide(speech(2) + quiet(1)) else {
            Issue.record("expected a cut")
            return
        }
        #expect(count > 32_000 && count < 40_000)
    }

    @Test func cutsLongSpeechAtItsQuietestPoint() {
        let samples = speech(6) + quiet(0.12) + speech(1.5)
        guard case .cut(let count, true) = segmenter.decide(samples) else {
            Issue.record("expected a forced cut")
            return
        }
        #expect(count >= 96_000 && count <= 98_000)
    }

    @Test func dropsSilence() {
        #expect(segmenter.decide(quiet(1)) == .wait)
        #expect(segmenter.decide(quiet(3)) == .skip(40_000))
    }
}
