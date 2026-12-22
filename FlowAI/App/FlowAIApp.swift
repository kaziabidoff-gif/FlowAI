import SwiftUI

@main
struct FlowAIApp: App {
    @State private var panelController = FloatingPanelController()

    var body: some Scene {
        MenuBarExtra("FlowAI", systemImage: "waveform") {
            MenuBarContent(panelController: panelController)
        }
        .menuBarExtraStyle(.menu)
    }
}
