import AppKit
import Testing
@testable import FlowAI

@MainActor
struct TextInsertionServiceTests {
    /// A private pasteboard, so tests never touch the real clipboard or send keystrokes.
    @MainActor
    final class Fixture {
        let pasteboard = NSPasteboard.withUniqueName()
        var canPost = true
        var secureInput = false
        var accessRequests = 0
        var pastedStrings: [String?] = []
        var duringPaste: () -> Void = {}
        /// `false` imitates an app with nowhere to paste.
        var appReadsClipboard = true

        func makeService() -> TextInsertionService {
            var environment = TextInsertionEnvironment()
            environment.canPostEvents = { self.canPost }
            environment.requestPostAccess = { self.accessRequests += 1 }
            environment.isSecureInputEnabled = { self.secureInput }
            environment.modifiersHeld = { false }
            environment.postPaste = {
                if self.appReadsClipboard {
                    self.pastedStrings.append(self.pasteboard.string(forType: .string))
                }
                self.duringPaste()
                return true
            }
            environment.openURL = { _ in true }
            return TextInsertionService(
                pasteboard: pasteboard,
                environment: environment,
                restoreDelay: .zero,
                confirmTimeout: .milliseconds(50)
            )
        }

        func copy(_ text: String) {
            pasteboard.clearContents()
            pasteboard.setString(text, forType: .string)
        }

        var clipboard: String? { pasteboard.string(forType: .string) }
    }

    @Test func pastesThenRestoresTheClipboard() async {
        let fixture = Fixture()
        defer { fixture.pasteboard.releaseGlobally() }
        fixture.copy("earlier")

        let result = await fixture.makeService().insert("dictated")

        #expect(result == .pasted)
        #expect(fixture.pastedStrings == ["dictated"])
        #expect(fixture.clipboard == "earlier")
    }

    @Test func keepsTheTextWhenNothingReadsIt() async {
        let fixture = Fixture()
        defer { fixture.pasteboard.releaseGlobally() }
        fixture.copy("earlier")
        fixture.appReadsClipboard = false

        let result = await fixture.makeService().insert("dictated")

        #expect(result == .unconfirmed)
        #expect(fixture.clipboard == "dictated")
    }

    @Test func keepsSomethingCopiedDuringThePaste() async {
        let fixture = Fixture()
        defer { fixture.pasteboard.releaseGlobally() }
        fixture.copy("earlier")
        fixture.duringPaste = { fixture.copy("newer") }

        await fixture.makeService().insert("dictated")

        #expect(fixture.clipboard == "newer")
    }

    @Test func onlyCopiesWithoutAccessibility() async {
        let fixture = Fixture()
        defer { fixture.pasteboard.releaseGlobally() }
        fixture.canPost = false

        let service = fixture.makeService()
        let result = await service.insert("dictated")

        #expect(result == .copiedNeedsAccessibility)
        #expect(service.lastResult == result)
        #expect(fixture.accessRequests == 1)
        #expect(fixture.pastedStrings.isEmpty)
        #expect(fixture.clipboard == "dictated")
    }

    @Test func onlyCopiesDuringSecureInput() async {
        let fixture = Fixture()
        defer { fixture.pasteboard.releaseGlobally() }
        fixture.secureInput = true

        let result = await fixture.makeService().insert("dictated")

        #expect(result == .copiedSecureInput)
        #expect(fixture.pastedStrings.isEmpty)
        #expect(fixture.clipboard == "dictated")
    }
}
