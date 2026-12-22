import Carbon.HIToolbox
import Foundation

/// A key plus modifiers, using Carbon's virtual key codes and modifier flags.
struct HotKeyShortcut: Equatable {
    let keyCode: UInt32
    let modifiers: UInt32

    /// Control + Shift + Space.
    static let `default` = HotKeyShortcut(
        keyCode: UInt32(kVK_Space),
        modifiers: UInt32(controlKey | shiftKey)
    )

    static let keyCodeKey = "globalHotKeyKeyCode"
    static let modifiersKey = "globalHotKeyModifiers"

    /// macOS 15.0 and 15.1 refuse shortcuts whose only modifiers are Option or Shift,
    /// so Command or Control is required.
    var isValid: Bool {
        modifiers & UInt32(cmdKey | controlKey) != 0
    }

    /// The saved shortcut, or the default if nothing usable is saved.
    static func load(from defaults: UserDefaults) -> HotKeyShortcut {
        guard
            let keyCode = (defaults.object(forKey: keyCodeKey) as? Int).flatMap(UInt32.init(exactly:)),
            let modifiers = (defaults.object(forKey: modifiersKey) as? Int).flatMap(UInt32.init(exactly:))
        else { return .default }

        let shortcut = HotKeyShortcut(keyCode: keyCode, modifiers: modifiers)
        return shortcut.isValid ? shortcut : .default
    }

    func save(to defaults: UserDefaults) {
        defaults.set(Int(keyCode), forKey: Self.keyCodeKey)
        defaults.set(Int(modifiers), forKey: Self.modifiersKey)
    }

    /// For messages, e.g. "⌃⇧Space".
    var displayName: String {
        let symbols = [(controlKey, "⌃"), (optionKey, "⌥"), (shiftKey, "⇧"), (cmdKey, "⌘")]
            .filter { modifiers & UInt32($0.0) != 0 }
            .map(\.1)
            .joined()
        let key = keyCode == UInt32(kVK_Space) ? "Space" : "(key \(keyCode))"
        return symbols + key
    }
}
