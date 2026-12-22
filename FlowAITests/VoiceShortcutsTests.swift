import Foundation
import Testing
@testable import FlowAI

struct VoiceShortcutsTests {
    private let shortcuts = VoiceShortcuts("""
        # code 9 = ignored
        code 4 = Office: $5\\nSecond line
        code 14 = Fourteen
        my email = me@example.com
        broken line
        """)

    @Test(arguments: ["code 4", "Code four", "code, 4", "Code-4", "code4"])
    func matchesHoweverItIsWritten(spoken: String) {
        #expect(shortcuts.expand(spoken) == "Office: $5\nSecond line")
    }

    @Test func leavesOrdinarySpeechAlone() {
        for text in ["the code for this", "code 44", "barcode 4", "code 9"] {
            #expect(shortcuts.expand(text) == text)
        }
        #expect(shortcuts.expand("Send it to my email today, code 14.") == "Send it to me@example.com today, Fourteen.")
    }

    @Test func holdsBackAHalfSpokenCode() {
        #expect(shortcuts.holdingBack("please use code") == ("please use", "code"))
        #expect(shortcuts.holdingBack("please use this") == ("please use this", ""))
    }

    @Test func createsAFileWhoseExamplesAreOff() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "FlowAITests-\(UUID().uuidString).txt")
        defer { try? FileManager.default.removeItem(at: url) }
        _ = VoiceShortcuts.prepareFile(at: url)

        #expect(try String(contentsOf: url, encoding: .utf8).contains("code 4 = "))
        #expect(VoiceShortcuts.load(from: url).expand("code 4") == "code 4")
    }
}
