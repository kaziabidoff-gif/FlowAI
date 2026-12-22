import Carbon.HIToolbox

enum HotKeyEvent {
    case pressed
    case released
}

struct HotKeyRegistrationError: Error, Equatable {
    let status: OSStatus
}

/// Registers one system-wide shortcut. Tests substitute a fake.
@MainActor
protocol HotKeyRegistrar: AnyObject {
    func register(
        _ shortcut: HotKeyShortcut,
        handler: @escaping @MainActor (HotKeyEvent) -> Void
    ) throws(HotKeyRegistrationError)

    func unregister()
}

/// Carbon's `RegisterEventHotKey`, which needs no Accessibility or Input Monitoring permission.
@MainActor
final class CarbonHotKeyRegistrar: HotKeyRegistrar {
    private static let signature: OSType = 0x466C_7741 // "FlwA"

    private var hotKey: EventHotKeyRef?
    private var eventHandler: EventHandlerRef?
    private var handler: (@MainActor (HotKeyEvent) -> Void)?

    func register(
        _ shortcut: HotKeyShortcut,
        handler: @escaping @MainActor (HotKeyEvent) -> Void
    ) throws(HotKeyRegistrationError) {
        unregister()

        let events = [kEventHotKeyPressed, kEventHotKeyReleased].map {
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32($0))
        }
        // Carbon holds a pointer to `self`, so keep it alive until `unregister`.
        let context = Unmanaged.passRetained(self)
        var status = InstallEventHandler(
            GetApplicationEventTarget(),
            { _, event, context in
                guard let event, let context else { return OSStatus(eventNotHandledErr) }
                // Carbon delivers hot key events on the main thread.
                nonisolated(unsafe) let unsafeEvent = event
                nonisolated(unsafe) let unsafeContext = context
                return MainActor.assumeIsolated {
                    Unmanaged<CarbonHotKeyRegistrar>.fromOpaque(unsafeContext)
                        .takeUnretainedValue()
                        .handle(unsafeEvent)
                }
            },
            events.count,
            events,
            context.toOpaque(),
            &eventHandler
        )
        guard status == noErr else {
            context.release()
            throw HotKeyRegistrationError(status: status)
        }
        self.handler = handler

        status = RegisterEventHotKey(
            shortcut.keyCode,
            shortcut.modifiers,
            EventHotKeyID(signature: Self.signature, id: 1),
            GetApplicationEventTarget(),
            0,
            &hotKey
        )
        guard status == noErr else {
            unregister()
            throw HotKeyRegistrationError(status: status)
        }
    }

    func unregister() {
        if let hotKey {
            UnregisterEventHotKey(hotKey)
            self.hotKey = nil
        }
        handler = nil
        if let eventHandler {
            RemoveEventHandler(eventHandler)
            self.eventHandler = nil
            // Balances `passRetained` in `register`.
            Unmanaged.passUnretained(self).release()
        }
    }

    private func handle(_ event: EventRef) -> OSStatus {
        var id = EventHotKeyID()
        let status = GetEventParameter(
            event,
            EventParamName(kEventParamDirectObject),
            EventParamType(typeEventHotKeyID),
            nil,
            MemoryLayout<EventHotKeyID>.size,
            nil,
            &id
        )
        guard status == noErr, id.signature == Self.signature else {
            return OSStatus(eventNotHandledErr)
        }
        switch Int(GetEventKind(event)) {
        case kEventHotKeyPressed: handler?(.pressed)
        case kEventHotKeyReleased: handler?(.released)
        default: return OSStatus(eventNotHandledErr)
        }
        return noErr
    }
}
