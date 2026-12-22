import AppKit
import Testing
@testable import FlowAI

@MainActor
struct FloatingPanelControllerTests {
    /// Each test uses its own autosave name so the real saved position is untouched.
    private let autosaveName = "FlowAITests-\(UUID().uuidString)"

    private func makeController() -> FloatingPanelController {
        FloatingPanelController(
            microphone: FakeMicrophoneSystem(.authorized).makePermission(),
            dictation: makeDictation(),
            autosaveName: autosaveName
        )
    }

    private func makeDictation() -> DictationController {
        DictationController(
            audio: AudioCaptureService(input: AudioCaptureServiceTests.FakeInput(), isAuthorized: { false }),
            recognizer: WhisperRecognizer(modelURL: URL(filePath: "/nonexistent")),
            insertion: TextInsertionService()
        )
    }

    private func cleanUp(_ controller: FloatingPanelController) {
        controller.hide()
        NSWindow.removeFrame(usingName: autosaveName)
    }

    @Test func startsHiddenWithoutCreatingAPanel() {
        let controller = makeController()
        #expect(!controller.isVisible)
        #expect(controller.panel == nil)
    }

    @Test func toggleShowsThenHides() throws {
        let controller = makeController()
        defer { cleanUp(controller) }

        controller.toggle()
        let panel = try #require(controller.panel)
        #expect(controller.isVisible)
        #expect(panel.isVisible)

        controller.toggle()
        #expect(!controller.isVisible)
        #expect(!panel.isVisible)
    }

    @Test func closeButtonUpdatesStateAndPanelIsReused() throws {
        let controller = makeController()
        defer { cleanUp(controller) }

        controller.show()
        let panel = try #require(controller.panel)
        panel.performClose(nil)
        #expect(!controller.isVisible)

        controller.show()
        #expect(controller.panel === panel)
        #expect(panel.isVisible)
    }

    @Test func panelIsConfiguredToFloatWithoutActivating() throws {
        let controller = makeController()
        defer { cleanUp(controller) }

        controller.show()
        let panel = try #require(controller.panel)
        #expect(panel.styleMask.contains(.nonactivatingPanel))
        #expect(panel.level == .floating)
        #expect(!panel.hidesOnDeactivate)
        #expect(panel.collectionBehavior.contains(.canJoinAllSpaces))
        #expect(panel.collectionBehavior.contains(.fullScreenAuxiliary))
    }

    @Test func positionIsRestoredByANewController() throws {
        let first = makeController()
        defer { cleanUp(first) }
        first.show()
        let firstPanel = try #require(first.panel)
        let moved = NSPoint(x: firstPanel.frame.origin.x - 120, y: firstPanel.frame.origin.y - 80)
        firstPanel.setFrameOrigin(moved)
        firstPanel.saveFrame(usingName: autosaveName)
        first.hide()
        // AppKit lets only one window at a time own an autosave name.
        firstPanel.setFrameAutosaveName("")

        let second = makeController()
        defer { second.hide() }
        second.show()
        #expect(try #require(second.panel).frame.origin == moved)
    }

    @Test func showingThePanelRefreshesMicrophoneStatus() {
        let system = FakeMicrophoneSystem(.notDetermined)
        let microphone = system.makePermission()
        let controller = FloatingPanelController(
            microphone: microphone,
            dictation: makeDictation(),
            autosaveName: autosaveName
        )
        defer { cleanUp(controller) }

        system.status = .authorized
        controller.show()
        #expect(microphone.status == .authorized)
    }
}
