import AppKit
import SwiftUI

private let accent = Color(red: 0.24, green: 0.82, blue: 0.70)

struct DictationIndicatorView: View {
    let dictation: DictationController
    let indicator: DictationIndicator

    var body: some View {
        let radius: CGFloat = indicator.isExpanded ? 24 : 28
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        Group {
            if indicator.isExpanded {
                expanded
            } else {
                compact
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            ZStack {
                GlassBackground(cornerRadius: radius)
                shape.fill(Color(white: 0.08).opacity(0.55))
            }
        }
        .overlay(shape.strokeBorder(.white.opacity(0.14), lineWidth: 1))
        .shadow(color: .black.opacity(0.35), radius: 9, y: 4)
        .padding(12)
        .environment(\.colorScheme, .dark)
    }

    private var compact: some View {
        HStack(spacing: 8) {
            HStack(spacing: 10) {
                StateIcon(dictation: dictation)
                StatusText(dictation: dictation)
                if dictation.phase != .idle {
                    Waveform(dictation: dictation, bars: 12)
                        .frame(width: 58, height: 22)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .overlay(DragHandle())
            PrimaryControls(dictation: dictation)
            ExpandButton(indicator: indicator)
            SettingsMenu(dictation: dictation, indicator: indicator)
        }
        .padding(.leading, 14)
        .padding(.trailing, 10)
    }

    private var expanded: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                HStack(spacing: 10) {
                    StateIcon(dictation: dictation)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("FlowAI").font(.system(size: 13, weight: .semibold))
                        StatusText(dictation: dictation)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(DragHandle())
                SettingsMenu(dictation: dictation, indicator: indicator)
                ExpandButton(indicator: indicator)
            }
            Waveform(dictation: dictation, bars: 40)
                .frame(height: 34)
                .overlay(DragHandle())
            TranscriptView(dictation: dictation)
            HStack(spacing: 12) {
                PrimaryControls(dictation: dictation)
            }
        }
        .padding(14)
    }
}

// Each part reads only the state it shows, so a new word redraws the transcript alone.

private struct StateIcon: View {
    let dictation: DictationController

    var body: some View {
        ZStack {
            Circle().fill(tint.opacity(0.18))
            if dictation.phase == .transcribing || dictation.phase == .inserting {
                ProgressView().controlSize(.small)
            } else {
                Image(systemName: symbol)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(tint)
            }
        }
        .frame(width: 32, height: 32)
        .accessibilityHidden(true)
    }

    private var symbol: String {
        switch dictation.phase {
        case .recording: "mic.fill"
        case .paused: "pause.fill"
        case .transcribing, .inserting: "waveform"
        case .idle: dictation.hasError ? "exclamationmark.triangle.fill" : "checkmark"
        }
    }

    private var tint: Color {
        switch dictation.phase {
        case .recording: accent
        case .paused: .orange
        case .transcribing, .inserting: .white
        case .idle: dictation.hasError ? .orange : accent
        }
    }
}

private struct StatusText: View {
    let dictation: DictationController

    var body: some View {
        Text(status)
            .font(.system(size: 12))
            .foregroundStyle(.white.opacity(0.82))
            .lineLimit(dictation.phase == .idle || dictation.warning != nil ? 3 : 1)
            .minimumScaleFactor(0.85)
    }

    private var status: String {
        switch dictation.phase {
        case .recording: dictation.warning ?? (dictation.isHolding ? "Click a text field" : "Listening")
        case .paused: dictation.message ?? "Paused"
        case .transcribing: "Transcribing…"
        case .inserting: "Inserting…"
        case .idle: dictation.message ?? "Ready"
        }
    }
}

/// Bars drawn from the loudness of what the microphone actually recorded.
private struct Waveform: View {
    let dictation: DictationController
    let bars: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if dictation.phase == .recording {
            // Ticks only while the microphone is open.
            TimelineView(.periodic(from: .now, by: reduceMotion ? 0.25 : 0.05)) { _ in
                // Read here, not inside the drawing, or SwiftUI sees no change and never redraws.
                WaveformBars(levels: dictation.inputLevels(bars: bars), color: accent)
            }
        } else {
            WaveformBars(levels: Array(repeating: 0, count: bars), color: .white.opacity(0.25))
        }
    }
}

private struct WaveformBars: View {
    let levels: [Float]
    let color: Color

    var body: some View {
        Canvas { context, size in
            let step = size.width / CGFloat(levels.count)
            for (index, level) in levels.enumerated() {
                // Square root, so quiet speech still shows.
                let strength = CGFloat(min(1, (level * 5).squareRoot()))
                let height = 3 + strength * (size.height - 3)
                let bar = CGRect(
                    x: CGFloat(index) * step + step * 0.2,
                    y: (size.height - height) / 2,
                    width: step * 0.6,
                    height: height
                )
                context.fill(Path(roundedRect: bar, cornerRadius: step * 0.3), with: .color(color))
            }
        }
        .accessibilityHidden(true)
    }
}

/// Recent words stay in view; earlier ones can be scrolled to.
private struct TranscriptView: View {
    let dictation: DictationController

    var body: some View {
        ScrollView {
            text
                .font(.system(size: 13))
                .lineSpacing(3)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
        }
        .defaultScrollAnchor(.bottom)
        .frame(maxHeight: .infinity)
        .background(.black.opacity(0.22), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    /// Final words, followed by the provisional ones dimmed.
    private var text: Text {
        let done = dictation.transcript ?? ""
        guard !done.isEmpty || !dictation.partial.isEmpty else {
            return Text("Your words appear here.").foregroundStyle(.white.opacity(0.4))
        }
        let partial = Text(dictation.partial).foregroundStyle(.white.opacity(0.5))
        return Text("\(done) \(partial)")
    }
}

/// Pause or resume, stop and cancel, as the state allows.
private struct PrimaryControls: View {
    let dictation: DictationController

    var body: some View {
        switch dictation.phase {
        case .recording:
            PillButton("Pause", symbol: "pause.fill") { dictation.pause() }
            stop
            cancel
        case .paused:
            PillButton("Resume", symbol: "play.fill") { dictation.resume() }
            stop
            cancel
        case .transcribing, .inserting:
            cancel
        case .idle:
            if dictation.insertion.lastResult == .copiedNeedsAccessibility {
                PillButton("Open Accessibility Settings", symbol: "lock.open.fill") {
                    dictation.insertion.openAccessibilitySettings()
                }
            }
        }
    }

    private var stop: some View {
        PillButton("Stop and insert", symbol: "stop.fill", tint: accent) {
            Task { await dictation.finish() }
        }
    }

    private var cancel: some View {
        PillButton("Cancel dictation", symbol: "xmark") { dictation.cancel() }
    }
}

private struct ExpandButton: View {
    let indicator: DictationIndicator

    var body: some View {
        PillButton(
            indicator.isExpanded ? "Collapse" : "Expand",
            symbol: indicator.isExpanded ? "chevron.down" : "chevron.up"
        ) {
            indicator.toggleExpanded()
        }
    }
}

private struct SettingsMenu: View {
    let dictation: DictationController
    let indicator: DictationIndicator

    var body: some View {
        Menu {
            Toggle("Insert While Speaking", isOn: Binding(
                get: { dictation.isLive },
                set: { indicator.setInsertsWhileSpeaking($0) }
            ))
            // The live loop is chosen when recording starts.
            .disabled(dictation.phase != .idle)
            Button("Edit Voice Shortcuts…") {
                NSWorkspace.shared.open(VoiceShortcuts.prepareFile())
            }
            Divider()
            Button("Microphone Settings…") { open("Privacy_Microphone") }
            Button("Accessibility Settings…") { dictation.insertion.openAccessibilitySettings() }
            Divider()
            Button("Reset Window Position") { indicator.resetPosition() }
        } label: {
            Image(systemName: "gearshape.fill")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white.opacity(0.85))
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .frame(width: 28, height: 28)
        .background(.white.opacity(0.09), in: Circle())
        .help("Settings")
        .accessibilityLabel("Settings")
    }

    private func open(_ pane: String) {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane)") {
            NSWorkspace.shared.open(url)
        }
    }
}

/// Drawn with explicit colours, because system buttons look disabled in a window that is never key.
private struct PillButton: View {
    let label: String
    let symbol: String
    var tint: Color?
    let action: () -> Void
    @State private var isHovering = false

    init(_ label: String, symbol: String, tint: Color? = nil, action: @escaping () -> Void) {
        self.label = label
        self.symbol = symbol
        self.tint = tint
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(tint == nil ? .white.opacity(0.85) : .black.opacity(0.8))
                .frame(width: 28, height: 28)
                .background(tint ?? .white.opacity(isHovering ? 0.18 : 0.09), in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
        .help(label)
        .accessibilityLabel(label)
    }
}

/// Native blur of what is behind the window, kept active although the window is not.
private struct GlassBackground: NSViewRepresentable {
    let cornerRadius: CGFloat

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .hudWindow
        view.blendingMode = .behindWindow
        view.state = .active
        view.maskImage = Self.mask(cornerRadius)
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {
        if view.maskImage?.capInsets.top != cornerRadius {
            view.maskImage = Self.mask(cornerRadius)
        }
    }

    /// A stretchable rounded rectangle; behind-window blur ignores SwiftUI clipping.
    private static func mask(_ radius: CGFloat) -> NSImage {
        let size = NSSize(width: radius * 2 + 1, height: radius * 2 + 1)
        let image = NSImage(size: size, flipped: false) { rect in
            NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
            return true
        }
        image.capInsets = NSEdgeInsets(top: radius, left: radius, bottom: radius, right: radius)
        image.resizingMode = .stretch
        return image
    }
}

/// Dragging anywhere it covers moves the window, without giving it focus.
private struct DragHandle: NSViewRepresentable {
    final class View: NSView {
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override func mouseDown(with event: NSEvent) { window?.performDrag(with: event) }
        override func resetCursorRects() { addCursorRect(bounds, cursor: .openHand) }
    }

    func makeNSView(context: Context) -> View { View() }
    func updateNSView(_ view: View, context: Context) {}
}
