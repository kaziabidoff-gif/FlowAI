import AppKit
import Observation
import SwiftUI

/// A panel that can never take keyboard focus from the app being dictated into.
private final class IndicatorPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// Lets the first click work, although the panel is never key.
private final class IndicatorHost<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// The draggable dictation pill: its window, position and expanded state.
@MainActor
@Observable
final class DictationIndicator: NSObject {
    static let width: CGFloat = 392
    static let expandedKey = "dictationIndicatorExpanded"

    /// Window heights, including room for the shadow.
    static func height(expanded: Bool) -> CGFloat { expanded ? 276 : 80 }

    private(set) var isExpanded: Bool

    @ObservationIgnored private let dictation: DictationController
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private(set) var panel: NSPanel?
    @ObservationIgnored private var hideTask: Task<Void, Never>?
    @ObservationIgnored private var settleTask: Task<Void, Never>?
    /// The position the user chose. Only dragging changes it.
    @ObservationIgnored private var anchor: CGPoint?
    @ObservationIgnored private var placements = 0

    init(dictation: DictationController, defaults: UserDefaults = .standard) {
        self.dictation = dictation
        self.defaults = defaults
        anchor = IndicatorPlacement.load(from: defaults)
        isExpanded = defaults.bool(forKey: Self.expandedKey)
        super.init()
    }

    func show() {
        hideTask?.cancel()
        let panel = self.panel ?? makePanel()
        self.panel = panel
        place(animated: false)
        panel.orderFrontRegardless()
    }

    /// Leaves the result up briefly, longer if there is something to read.
    func finish(needsAttention: Bool) {
        hideTask?.cancel()
        hideTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(needsAttention ? 6 : 1.5))
            guard !Task.isCancelled else { return }
            self?.panel?.orderOut(nil)
        }
    }

    /// Grows upward from the chosen spot, and shrinks back to it.
    func toggleExpanded() {
        isExpanded.toggle()
        defaults.set(isExpanded, forKey: Self.expandedKey)
        place(animated: !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)
    }

    func setInsertsWhileSpeaking(_ value: Bool) {
        dictation.isLive = value
        defaults.set(value, forKey: "liveDictation")
    }

    func resetPosition() {
        anchor = nil
        defaults.removeObject(forKey: IndicatorPlacement.key)
        place(animated: false)
    }

    private func place(animated: Bool) {
        // Leave the panel alone mid-drag; it is placed when the mouse is released.
        guard let panel, !(panel.isVisible && NSEvent.pressedMouseButtons & 1 != 0) else { return }
        let main = NSScreen.main
        let screens = ([main].compactMap(\.self) + NSScreen.screens.filter { $0 != main }).map(\.visibleFrame)
        let size = CGSize(width: Self.width, height: Self.height(expanded: isExpanded))
        let frame = IndicatorPlacement.frame(anchor: anchor, size: size, screens: screens)
        placements += 1
        if animated, panel.isVisible {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.2
                panel.animator().setFrame(frame, display: true)
            } completionHandler: { [weak self] in
                MainActor.assumeIsolated { self?.placements -= 1 }
            }
        } else {
            panel.setFrame(frame, display: true)
            placements -= 1
        }
    }

    @objc private func panelMoved() {
        guard placements == 0, let panel else { return }
        anchor = panel.frame.origin
        settleTask?.cancel()
        settleTask = Task { [weak self] in
            while NSEvent.pressedMouseButtons & 1 != 0 {
                try? await Task.sleep(for: .milliseconds(100))
            }
            guard !Task.isCancelled, let self else { return }
            // Bring it fully back on screen, then remember it.
            place(animated: false)
            anchor = panel.frame.origin
            IndicatorPlacement.save(panel.frame.origin, to: defaults)
        }
    }

    private func makePanel() -> NSPanel {
        let panel = IndicatorPanel(
            contentRect: NSRect(x: 0, y: 0, width: Self.width, height: Self.height(expanded: isExpanded)),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.level = .statusBar
        panel.hidesOnDeactivate = false
        panel.canHide = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        // The view draws its own, following the rounded shape.
        panel.hasShadow = false
        panel.appearance = NSAppearance(named: .darkAqua)
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        let host = IndicatorHost(rootView: DictationIndicatorView(dictation: dictation, indicator: self))
        // The window is sized here, not by SwiftUI, so updates never move it.
        host.sizingOptions = []
        panel.contentView = host
        NotificationCenter.default.addObserver(
            self, selector: #selector(panelMoved), name: NSWindow.didMoveNotification, object: panel
        )
        return panel
    }
}
