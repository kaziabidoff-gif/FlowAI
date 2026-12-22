import SwiftUI

@main
struct FlowAIApp: App {
    @State private var microphone: MicrophonePermission
    @State private var panelController: FloatingPanelController

    init() {
        let microphone = MicrophonePermission()
        _microphone = State(initialValue: microphone)
        _panelController = State(initialValue: FloatingPanelController(microphone: microphone))
    }

    var body: some Scene {
        MenuBarExtra("FlowAI", systemImage: "waveform") {
            MenuBarContent(panelController: panelController, microphone: microphone)
        }
        .menuBarExtraStyle(.menu)
    }
}
