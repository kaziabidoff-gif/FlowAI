import Observation
import OSLog

/// FlowAI's global shortcut: what is registered, whether that worked, and what it does.
@MainActor
@Observable
final class GlobalHotKey {
    let shortcut: HotKeyShortcut
    private(set) var registrationError: HotKeyRegistrationError?

    @ObservationIgnored var onPress: () -> Void = {}
    /// Unused for now; push-to-talk will need it.
    @ObservationIgnored var onRelease: () -> Void = {}

    @ObservationIgnored private let registrar: any HotKeyRegistrar
    @ObservationIgnored private let logger = Logger(subsystem: "com.kaziabid.FlowAI", category: "HotKey")

    init(shortcut: HotKeyShortcut, registrar: any HotKeyRegistrar) {
        self.shortcut = shortcut
        self.registrar = registrar
    }

    func register() {
        do {
            try registrar.register(shortcut) { [weak self] event in
                switch event {
                case .pressed: self?.onPress()
                case .released: self?.onRelease()
                }
            }
            registrationError = nil
            logger.notice("Registered global shortcut \(self.shortcut.displayName, privacy: .public)")
        } catch {
            registrationError = error
            logger.error("Could not register global shortcut: OSStatus \(error.status)")
        }
    }

    func unregister() {
        registrar.unregister()
    }
}
