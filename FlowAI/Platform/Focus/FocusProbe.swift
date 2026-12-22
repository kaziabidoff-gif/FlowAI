import AppKit
import ApplicationServices

/// What has keyboard focus at this moment. Never cached: ask again before every insertion.
struct FocusState: Equatable {
    enum Kind: Equatable {
        /// A place to type.
        case text
        /// The app does not say. The paste is tried, and checked by whether the text is read.
        case unknown
        case secure
        case notText
    }

    var pid: pid_t
    /// Only for telling one place from another, never for acting on.
    var element: AnyHashable?
    var kind: Kind
    /// Whether text typed here needs a space first, if the app reveals what precedes the cursor.
    var needsSpace: Bool?
    /// The Accessibility role, for diagnosing apps that behave unexpectedly.
    var role: String?
}

/// Reads focus through the Accessibility API.
enum FocusProbe {
    /// `nil` when FlowAI itself has focus, or nothing does.
    static func current() -> FocusState? {
        // The system-wide element also finds panels such as Spotlight, whose app is not frontmost.
        var element = focused(in: AXUIElementCreateSystemWide())
        var pid: pid_t = 0
        if let element {
            AXUIElementGetPid(element, &pid)
        }
        if pid == 0, let front = NSWorkspace.shared.frontmostApplication {
            pid = front.processIdentifier
            element = focused(in: AXUIElementCreateApplication(pid))
        }
        guard pid != 0, pid != ProcessInfo.processInfo.processIdentifier else { return nil }
        guard let element else { return FocusState(pid: pid, element: nil, kind: .unknown) }
        let role = string(element, kAXRoleAttribute)
        return FocusState(
            pid: pid,
            element: AnyHashable(element),
            kind: kind(
                role: role,
                subrole: string(element, kAXSubroleAttribute),
                canMoveCursor: isSettable(element, kAXSelectedTextRangeAttribute)
            ),
            needsSpace: needsSpace(element),
            role: role
        )
    }

    static func kind(role: String?, subrole: String?, canMoveCursor: Bool) -> FocusState.Kind {
        if subrole == kAXSecureTextFieldSubrole { return .secure }
        if canMoveCursor { return .text }
        switch role {
        case kAXTextFieldRole, kAXTextAreaRole, kAXComboBoxRole:
            return .text
        case kAXButtonRole, kAXImageRole, kAXListRole, kAXOutlineRole, kAXTableRole, kAXRowRole, kAXCellRole,
             kAXMenuRole, kAXMenuItemRole, kAXMenuBarRole, kAXSliderRole, kAXCheckBoxRole,
             kAXRadioButtonRole, kAXPopUpButtonRole, kAXToolbarRole, kAXTabGroupRole, kAXStaticTextRole,
             kAXScrollAreaRole, "AXLink":
            return .notText
        default:
            // Windows, groups and web areas: browsers, Electron apps and apps that draw their
            // own text can report only these even while the user is typing.
            return .unknown
        }
    }

    private static func focused(in parent: AXUIElement) -> AXUIElement? {
        // An app that has hung must not hang dictation.
        AXUIElementSetMessagingTimeout(parent, 0.5)
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(parent, kAXFocusedUIElementAttribute as CFString, &value) == .success,
              let value, CFGetTypeID(value) == AXUIElementGetTypeID()
        else { return nil }
        let element = value as! AXUIElement
        AXUIElementSetMessagingTimeout(element, 0.5)
        return element
    }

    private static func string(_ element: AXUIElement, _ attribute: String) -> String? {
        var value: CFTypeRef?
        AXUIElementCopyAttributeValue(element, attribute as CFString, &value)
        return value as? String
    }

    private static func isSettable(_ element: AXUIElement, _ attribute: String) -> Bool {
        var settable = DarwinBoolean(false)
        AXUIElementIsAttributeSettable(element, attribute as CFString, &settable)
        return settable.boolValue
    }

    /// Looks at the one character before the cursor or selection.
    private static func needsSpace(_ element: AXUIElement) -> Bool? {
        var value: CFTypeRef?
        var range = CFRange()
        guard AXUIElementCopyAttributeValue(element, kAXSelectedTextRangeAttribute as CFString, &value) == .success,
              let value, CFGetTypeID(value) == AXValueGetTypeID(),
              AXValueGetValue(value as! AXValue, .cfRange, &range)
        else { return nil }
        guard range.location > 0 else { return false }
        var before = CFRange(location: range.location - 1, length: 1)
        var text: CFTypeRef?
        guard let query = AXValueCreate(.cfRange, &before),
              AXUIElementCopyParameterizedAttributeValue(
                element, kAXStringForRangeParameterizedAttribute as CFString, query, &text
              ) == .success,
              let character = (text as? String)?.last
        else { return nil }
        return !character.isWhitespace && !"([{\"'“‘".contains(character)
    }
}
