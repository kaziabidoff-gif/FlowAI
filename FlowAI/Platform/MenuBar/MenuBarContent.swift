import AppKit
import AVFoundation
import SwiftUI

struct MenuBarContent: View {
    let panelController: FloatingPanelController
    let microphone: MicrophonePermission
    let hotKey: GlobalHotKey
    let dictation: DictationController

    @Environment(\.openWindow) private var openWindow

    var body: some View {
        if let notice = Self.shortcutNotice(for: hotKey) {
            // Shown as a disabled menu item.
            Text(notice)
            Divider()
        }
        if let title = Self.microphoneTitle(for: microphone.status) {
            Button(title) {
                panelController.show()
            }
            Divider()
        }
        switch dictation.phase {
        case .idle:
            Button("Start Dictation") {
                dictation.start()
            }
        case .recording:
            Button("Stop Dictation") {
                Task { await dictation.finish() }
            }
            Button("Cancel Dictation") {
                dictation.cancel()
            }
        case .paused:
            Button("Resume Dictation") {
                dictation.resume()
            }
            Button("Stop Dictation") {
                Task { await dictation.finish() }
            }
            Button("Cancel Dictation") {
                dictation.cancel()
            }
        case .transcribing, .inserting:
            Text("Transcribing…")
            Button("Cancel Dictation") {
                dictation.cancel()
            }
        }
        if let message = dictation.message {
            Text(message)
        }
        if dictation.insertion.lastResult == .copiedNeedsAccessibility {
            Button("Open Accessibility Settings") {
                dictation.insertion.openAccessibilitySettings()
            }
        }
        Divider()
        Button(panelController.isVisible ? "Hide FlowAI" : "Show FlowAI") {
            panelController.toggle()
        }
        Divider()
        Button("Edit Voice Shortcuts…") {
            NSWorkspace.shared.open(VoiceShortcuts.prepareFile())
        }
        Button("Open Chat") {
            openWindow(id: ChatView.windowID)
            // A menu bar app is not activated automatically, so typing would go elsewhere.
            NSApplication.shared.activate()
        }
        Divider()
        Button("Quit FlowAI") {
            NSApplication.shared.terminate(nil)
        }
        .keyboardShortcut("q")
    }

    /// `nil` when the global shortcut registered.
    static func shortcutNotice(for hotKey: GlobalHotKey) -> String? {
        hotKey.registrationError == nil ? nil : "Shortcut \(hotKey.shortcut.displayName) Unavailable"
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
