import AppKit
import SwiftUI

struct MenuBarContent: View {
    let panelController: FloatingPanelController

    var body: some View {
        Button(panelController.isVisible ? "Hide FlowAI" : "Show FlowAI") {
            panelController.toggle()
        }
        Divider()
        Button("Quit FlowAI") {
            NSApplication.shared.terminate(nil)
        }
        .keyboardShortcut("q")
    }
}
