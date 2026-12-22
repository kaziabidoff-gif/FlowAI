import AppKit
import AVFoundation
import Observation

/// The app's view of microphone access. macOS is the source of truth,
/// so nothing here is persisted.
@MainActor
@Observable
final class MicrophonePermission: NSObject {
    static let settingsURL = URL(
        string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone"
    )!

    private(set) var status: AVAuthorizationStatus
    private(set) var isRequesting = false

    @ObservationIgnored private let currentStatus: () -> AVAuthorizationStatus
    @ObservationIgnored private let requestAccess: () async -> Bool
    @ObservationIgnored private let openURL: (URL) -> Bool

    init(
        currentStatus: @escaping () -> AVAuthorizationStatus = {
            AVCaptureDevice.authorizationStatus(for: .audio)
        },
        requestAccess: @escaping () async -> Bool = {
            await AVCaptureDevice.requestAccess(for: .audio)
        },
        openURL: @escaping (URL) -> Bool = { NSWorkspace.shared.open($0) },
        appNotifications: NotificationCenter = .default,
        workspaceNotifications: NotificationCenter = NSWorkspace.shared.notificationCenter
    ) {
        self.currentStatus = currentStatus
        self.requestAccess = requestAccess
        self.openURL = openURL
        status = currentStatus()
        super.init()

        // A menu in this app is opening.
        appNotifications.addObserver(
            self, selector: #selector(systemStateMayHaveChanged),
            name: NSMenu.didBeginTrackingNotification, object: nil
        )
        // The user switched apps, for example away from System Settings.
        workspaceNotifications.addObserver(
            self, selector: #selector(systemStateMayHaveChanged),
            name: NSWorkspace.didActivateApplicationNotification, object: nil
        )
    }

    func refresh() {
        status = currentStatus()
    }

    /// Shows the system prompt, but only if the user has never answered it.
    func request() async {
        refresh()
        guard status == .notDetermined, !isRequesting else { return }

        isRequesting = true
        defer { isRequesting = false }
        _ = await requestAccess()
        refresh()
    }

    /// Opens the Microphone privacy pane. The URL is undocumented, so the UI
    /// must also show the path in words.
    @discardableResult
    func openSettings() -> Bool {
        openURL(Self.settingsURL)
    }

    @objc private func systemStateMayHaveChanged() {
        refresh()
    }
}
