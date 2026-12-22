import AppKit
import ApplicationServices
import Carbon.HIToolbox
import Observation
import Synchronization

enum TextInsertionResult: Equatable {
    /// ⌘V was sent and the focused app read the text.
    case pasted
    /// ⌘V was sent but nothing read the text, so it stays on the clipboard.
    case unconfirmed
    /// Focus changed at the last moment, so nothing was sent.
    case notSent
    /// Accessibility access is missing, so the text was only copied.
    case copiedNeedsAccessibility
    /// A password field or similar has secure input on, so the text was only copied.
    case copiedSecureInput
    /// There was no app to paste into, so the text was only copied.
    case copiedNoTarget
    case failed
}

/// The system calls behind text insertion. Tests replace them.
struct TextInsertionEnvironment {
    // `AXIsProcessTrusted` notices access granted while the app is running.
    // `CGPreflightPostEventAccess` alone can keep its first answer until relaunch.
    var canPostEvents: () -> Bool = { AXIsProcessTrusted() || CGPreflightPostEventAccess() }
    var requestPostAccess: () -> Void = {
        // The value of `kAXTrustedCheckOptionPrompt`, which Swift 6 cannot reference directly.
        _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
    }
    var modifiersHeld: () -> Bool = {
        !CGEventSource.flagsState(.combinedSessionState)
            .isDisjoint(with: [.maskCommand, .maskControl, .maskShift, .maskAlternate])
    }
    var isSecureInputEnabled: () -> Bool = { IsSecureEventInputEnabled() }
    var postPaste: () -> Bool = { TextInsertionEnvironment.postCommandV() }
    var openURL: (URL) -> Bool = { NSWorkspace.shared.open($0) }

    private static func postCommandV() -> Bool {
        let source = CGEventSource(stateID: .combinedSessionState)
        let key = CGKeyCode(kVK_ANSI_V)
        guard
            let down = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: true),
            let up = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: false)
        else { return false }
        // Set explicitly so keys the user is still holding are not added.
        down.flags = .maskCommand
        up.flags = .maskCommand
        down.post(tap: .cghidEventTap)
        up.post(tap: .cghidEventTap)
        return true
    }
}

/// Supplies the text only when an app asks for it, which shows that the paste was processed.
private final class PasteProvider: NSObject, NSPasteboardItemDataProvider, Sendable {
    private let text: String
    private let read = Mutex(false)

    init(text: String) {
        self.text = text
    }

    var wasRead: Bool { read.withLock { $0 } }

    func pasteboard(
        _ pasteboard: NSPasteboard?,
        item: NSPasteboardItem,
        provideDataForType type: NSPasteboard.PasteboardType
    ) {
        item.setString(text, forType: type)
        read.withLock { $0 = true }
    }
}

/// Inserts text into the focused app by pasting it, then puts the clipboard back.
@MainActor
@Observable
final class TextInsertionService {
    private(set) var lastResult: TextInsertionResult?

    @ObservationIgnored private let pasteboard: NSPasteboard
    @ObservationIgnored private let environment: TextInsertionEnvironment
    @ObservationIgnored private let restoreDelay: Duration
    @ObservationIgnored private let confirmTimeout: Duration
    @ObservationIgnored private var hasRequestedAccess = false
    @ObservationIgnored private var isInserting = false

    /// Tells clipboard managers not to record the temporary contents.
    private static let transientType = NSPasteboard.PasteboardType("org.nspasteboard.TransientType")

    init(
        pasteboard: NSPasteboard = .general,
        environment: TextInsertionEnvironment = TextInsertionEnvironment(),
        restoreDelay: Duration = .milliseconds(500),
        confirmTimeout: Duration = .seconds(3)
    ) {
        self.confirmTimeout = confirmTimeout
        self.pasteboard = pasteboard
        self.environment = environment
        self.restoreDelay = restoreDelay
    }

    /// Whether pasting is currently allowed.
    var canPaste: Bool { environment.canPostEvents() }

    /// A password field or similar is taking input.
    var isSecureInputActive: Bool { environment.isSecureInputEnabled() }

    /// `isStillWanted` is asked just before ⌘V, as focus may have moved since the caller looked.
    /// Pass `false` for `leaveUnreadText` if the caller keeps the text and will try again.
    @discardableResult
    func insert(
        _ text: String,
        leaveUnreadText: Bool = true,
        isStillWanted: () -> Bool = { true }
    ) async -> TextInsertionResult {
        // A second insertion would save the first one's text as "the old clipboard".
        guard !isInserting, !text.isEmpty else { return .failed }
        isInserting = true
        defer { isInserting = false }

        let result = await performInsert(text, leaveUnreadText: leaveUnreadText, isStillWanted: isStillWanted)
        lastResult = result
        return result
    }

    /// Puts the text on the clipboard without pasting.
    func copy(_ text: String) -> TextInsertionResult {
        let result: TextInsertionResult = write(text) ? .copiedNoTarget : .failed
        lastResult = result
        return result
    }

    func openAccessibilitySettings() {
        // Undocumented but long-standing deep link.
        let link = "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
        if let url = URL(string: link) {
            _ = environment.openURL(url)
        }
    }

    private func performInsert(
        _ text: String,
        leaveUnreadText: Bool,
        isStillWanted: () -> Bool
    ) async -> TextInsertionResult {
        if environment.isSecureInputEnabled() {
            return write(text) ? .copiedSecureInput : .failed
        }
        guard environment.canPostEvents() else {
            if !hasRequestedAccess {
                hasRequestedAccess = true
                environment.requestPostAccess()
            }
            return write(text) ? .copiedNeedsAccessibility : .failed
        }

        // Keys still held from the shortcut could turn ⌘V into something else.
        await wait(upTo: .seconds(1)) { !environment.modifiersHeld() }

        guard isStillWanted() else { return .notSent }
        let previous = savedContents()
        let provider = PasteProvider(text: text)
        let item = NSPasteboardItem()
        item.setDataProvider(provider, forTypes: [.string])
        item.setData(Data(), forType: Self.transientType)
        pasteboard.clearContents()
        guard pasteboard.writeObjects([item]) else { return .failed }
        let ourChange = pasteboard.changeCount
        guard environment.postPaste() else {
            _ = write(text)
            return .failed
        }

        // Restore only once the text has been read, never on a timer alone.
        await wait(upTo: confirmTimeout) { provider.wasRead }
        guard provider.wasRead else {
            if pasteboard.changeCount == ourChange {
                if leaveUnreadText {
                    // Replace the promise with real text so ⌘V still works later.
                    _ = write(text)
                } else {
                    restore(previous)
                }
            }
            return .unconfirmed
        }
        try? await Task.sleep(for: restoreDelay)
        // Leave the clipboard alone if something else was copied in the meantime.
        if pasteboard.changeCount == ourChange {
            restore(previous)
        }
        return .pasted
    }

    private func restore(_ previous: [NSPasteboardItem]?) {
        guard let previous else { return }
        pasteboard.clearContents()
        pasteboard.writeObjects(previous)
    }

    private func wait(upTo limit: Duration, until done: () -> Bool) async {
        let deadline = ContinuousClock.now + limit
        while !done(), ContinuousClock.now < deadline, !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(20))
        }
    }

    private func write(_ text: String) -> Bool {
        let item = NSPasteboardItem()
        item.setString(text, forType: .string)
        pasteboard.clearContents()
        return pasteboard.writeObjects([item])
    }

    /// Copies of the current items, or `nil` if the user has denied clipboard reading.
    private func savedContents() -> [NSPasteboardItem]? {
        if #available(macOS 15.4, *), pasteboard.accessBehavior == .alwaysDeny {
            return nil
        }
        return pasteboard.pasteboardItems?.map { item in
            let copy = NSPasteboardItem()
            for type in item.types {
                if let data = item.data(forType: type) {
                    copy.setData(data, forType: type)
                }
            }
            return copy
        }
    }
}
