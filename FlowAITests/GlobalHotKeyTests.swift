import Carbon.HIToolbox
import Foundation
import Testing
@testable import FlowAI

/// Stands in for Carbon so tests never register a real system-wide shortcut.
@MainActor
final class FakeHotKeyRegistrar: HotKeyRegistrar {
    var failure: OSStatus?
    private(set) var registered: HotKeyShortcut?
    private var handler: (@MainActor (HotKeyEvent) -> Void)?

    func register(
        _ shortcut: HotKeyShortcut,
        handler: @escaping @MainActor (HotKeyEvent) -> Void
    ) throws(HotKeyRegistrationError) {
        if let failure { throw HotKeyRegistrationError(status: failure) }
        registered = shortcut
        self.handler = handler
    }

    func unregister() {
        registered = nil
        handler = nil
    }

    func send(_ event: HotKeyEvent) {
        handler?(event)
    }
}

@MainActor
struct GlobalHotKeyTests {
    private let registrar = FakeHotKeyRegistrar()

    private func makeHotKey() -> GlobalHotKey {
        GlobalHotKey(shortcut: .default, registrar: registrar)
    }

    @Test func forwardsPressAndRelease() {
        let hotKey = makeHotKey()
        var events: [HotKeyEvent] = []
        hotKey.onPress = { events.append(.pressed) }
        hotKey.onRelease = { events.append(.released) }

        hotKey.register()
        registrar.send(.pressed)
        registrar.send(.released)

        #expect(registrar.registered == .default)
        #expect(hotKey.registrationError == nil)
        #expect(events == [.pressed, .released])
    }

    @Test func unregisterStopsEvents() {
        let hotKey = makeHotKey()
        var presses = 0
        hotKey.onPress = { presses += 1 }

        hotKey.register()
        hotKey.unregister()
        registrar.send(.pressed)

        #expect(registrar.registered == nil)
        #expect(presses == 0)
    }

    @Test func recordsFailureAndClearsItOnSuccess() {
        let hotKey = makeHotKey()
        registrar.failure = OSStatus(eventHotKeyExistsErr)
        hotKey.register()
        #expect(hotKey.registrationError?.status == OSStatus(eventHotKeyExistsErr))
        #expect(MenuBarContent.shortcutNotice(for: hotKey) == "Shortcut ⌃⇧Space Unavailable")

        registrar.failure = nil
        hotKey.register()
        #expect(hotKey.registrationError == nil)
        #expect(MenuBarContent.shortcutNotice(for: hotKey) == nil)
    }
}

struct HotKeyShortcutTests {
    private func withDefaults(_ body: (UserDefaults) throws -> Void) throws {
        let name = "FlowAITests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        try body(defaults)
    }

    @Test func defaultIsControlShiftSpace() {
        #expect(HotKeyShortcut.default.keyCode == UInt32(kVK_Space))
        #expect(HotKeyShortcut.default.modifiers == UInt32(controlKey | shiftKey))
        #expect(HotKeyShortcut.default.displayName == "⌃⇧Space")
        #expect(HotKeyShortcut.default.isValid)
    }

    @Test func loadsDefaultWhenNothingIsSaved() throws {
        try withDefaults { #expect(HotKeyShortcut.load(from: $0) == .default) }
    }

    @Test func loadsWhatWasSaved() throws {
        try withDefaults { defaults in
            let shortcut = HotKeyShortcut(keyCode: UInt32(kVK_ANSI_F), modifiers: UInt32(cmdKey | optionKey))
            shortcut.save(to: defaults)
            #expect(HotKeyShortcut.load(from: defaults) == shortcut)
        }
    }

    @Test(arguments: [(49, optionKey | shiftKey), (49, 0), (-1, controlKey)])
    func ignoresUnusableSavedValues(keyCode: Int, modifiers: Int) throws {
        try withDefaults { defaults in
            defaults.set(keyCode, forKey: HotKeyShortcut.keyCodeKey)
            defaults.set(modifiers, forKey: HotKeyShortcut.modifiersKey)
            #expect(HotKeyShortcut.load(from: defaults) == .default)
        }
    }
}
