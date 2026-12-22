import AppKit
import Observation
import SwiftUI

/// Owns the floating panel and whether it is visible.
/// An `NSPanel` is used so that showing it does not activate FlowAI
/// and pull focus away from the app the user is working in.
@MainActor
@Observable
final class FloatingPanelController: NSObject, NSWindowDelegate {
    private(set) var isVisible = false

    @ObservationIgnored private let microphone: MicrophonePermission
    @ObservationIgnored private let dictation: DictationController
    @ObservationIgnored private let autosaveName: String
    @ObservationIgnored private(set) var panel: NSPanel?

    init(
        microphone: MicrophonePermission,
        dictation: DictationController,
        autosaveName: String = "FlowAIFloatingPanel"
    ) {
        self.microphone = microphone
        self.dictation = dictation
        self.autosaveName = autosaveName
        super.init()
    }

    func toggle() {
        if isVisible {
            hide()
        } else {
            show()
        }
    }

    func show() {
        microphone.refresh()
        let panel = self.panel ?? makePanel()
        self.panel = panel
        // FlowAI is not the active app, so `orderFront` is not enough.
        panel.orderFrontRegardless()
        isVisible = true
    }

    func hide() {
        panel?.orderOut(nil)
        isVisible = false
    }

    func windowWillClose(_ notification: Notification) {
        isVisible = false
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(
            contentRect: NSRect(origin: .zero, size: FloatingPanelView.size),
            styleMask: [.titled, .closable, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.title = "FlowAI"
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.hidesOnDeactivate = false
        // Stays up when FlowAI hides itself after the chat window closes.
        panel.canHide = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.contentView = NSHostingView(rootView: FloatingPanelView(microphone: microphone, dictation: dictation))
        panel.delegate = self

        if !panel.setFrameUsingName(autosaveName) {
            panel.center()
        }
        panel.setFrameAutosaveName(autosaveName)
        return panel
    }
}
