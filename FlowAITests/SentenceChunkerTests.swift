import Testing
@testable import FlowAI

struct SentenceChunkerTests {
    @Test func splitsAStreamIntoSentences() {
        var chunker = SentenceChunker()
        #expect(chunker.add("Version 3.") == [])
        #expect(chunker.add("5 is **out**. Next") == ["Version 3.5 is out."])
        #expect(chunker.add(" line\n\n") == ["Next line"])
        #expect(chunker.add("Done") == [])
        #expect(chunker.finish() == ["Done"])
        #expect(chunker.finish() == [])
    }
}
