import AppKit
import AVFoundation
import SwiftUI

struct MenuBarContent: View {
    let panelController: FloatingPanelController
    let microphone: MicrophonePermission

    var body: some View {
        if let title = Self.microphoneTitle(for: microphone.status) {
            Button(title) {
                panelController.show()
            }
            Divider()
        }
        Button(panelController.isVisible ? "Hide FlowAI" : "Show FlowAI") {
            panelController.toggle()
        }
        Divider()
        Button("Quit FlowAI") {
            NSApplication.shared.terminate(nil)
        }
        .keyboardShortcut("q")
    }

    /// `nil` when access is granted and there is nothing to report.
    static func microphoneTitle(for status: AVAuthorizationStatus) -> String? {
        switch status {
        case .authorized: nil
        case .notDetermined: "Microphone: Not Set Up"
        case .denied: "Microphone: Off"
        case .restricted: "Microphone: Restricted"
        @unknown default: "Microphone: Unknown"
        }
    }
}
