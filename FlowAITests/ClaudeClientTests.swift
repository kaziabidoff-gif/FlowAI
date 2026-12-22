import Foundation
import Testing
@testable import FlowAI

/// Answers requests from a canned response, so no test reaches the network.
private final class StubProtocol: URLProtocol {
    nonisolated(unsafe) static var status = 200
    nonisolated(unsafe) static var body = ""

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        let response = HTTPURLResponse(
            url: request.url!, statusCode: Self.status, httpVersion: nil, headerFields: nil
        )!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(Self.body.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
}

@Suite(.serialized)
struct ClaudeClientTests {
    private func collect(status: Int = 200, _ body: String) async -> (String, AIError?) {
        StubProtocol.status = status
        StubProtocol.body = body
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubProtocol.self]
        let client = ClaudeClient(session: URLSession(configuration: configuration))
        var text = ""
        do {
            for try await piece in client.reply(to: [ChatMessage(role: .user, text: "Hi")], apiKey: "test") {
                text += piece
            }
        } catch {
            return (text, error as? AIError)
        }
        return (text, nil)
    }

    private func stream(stopReason: String, end: Bool = true) -> String {
        """
        event: content_block_delta
        data: {"type":"content_block_delta","index":0,"delta":{"type":"thinking_delta","thinking":"x"}}

        data: {"type":"content_block_delta","index":1,"delta":{"type":"text_delta","text":"Hel"}}

        data: {"type":"content_block_delta","index":1,"delta":{"type":"text_delta","text":"lo"}}

        data: {"type":"message_delta","delta":{"stop_reason":"\(stopReason)"}}

        \(end ? #"data: {"type":"message_stop"}"# : "")

        """
    }

    @Test func streamsOnlyTheText() async {
        let (text, error) = await collect(stream(stopReason: "end_turn"))
        #expect(text == "Hello")
        #expect(error == nil)
    }

    @Test(arguments: [("refusal", AIError.refused), ("max_tokens", AIError.truncated)])
    func reportsStopReasons(reason: String, expected: AIError) async {
        #expect(await collect(stream(stopReason: reason)).1 == expected)
    }

    @Test func reportsACutOffStream() async {
        #expect(await collect(stream(stopReason: "end_turn", end: false)).1 == .interrupted)
    }

    @Test func mapsErrors() async {
        let overloaded = #"{"type":"error","error":{"type":"overloaded_error","message":"busy"}}"#
        #expect(await collect(status: 529, overloaded).1 == .overloaded)
        #expect(await collect("data: \(overloaded)\n").1 == .overloaded)
        #expect(await collect(status: 401, "").1 == .invalidKey)
    }

    @Test func buildsTheRequest() throws {
        let request = try ClaudeClient.request(for: [ChatMessage(role: .user, text: "Hi")], apiKey: "secret")
        let data = try #require(request.httpBody)
        let body = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])

        #expect(request.value(forHTTPHeaderField: "x-api-key") == "secret")
        #expect(request.value(forHTTPHeaderField: "anthropic-version") == "2026-10-21")
        #expect(body["model"] as? String == "claude-opus-5-6")
        #expect(body["stream"] as? Bool == true)
        #expect(!String(decoding: data, as: UTF8.self).contains("secret"))
    }
}
