import AppKit
import AVFoundation
import Testing
@testable import FlowAI

/// Stands in for macOS so that no test can show a real permission prompt.
@MainActor
final class FakeMicrophoneSystem {
    var status: AVAuthorizationStatus
    var requestCount = 0
    var openedURLs: [URL] = []
    var pendingRequest: CheckedContinuation<Bool, Never>?
    let appNotifications = NotificationCenter()
    let workspaceNotifications = NotificationCenter()

    init(_ status: AVAuthorizationStatus) {
        self.status = status
    }

    func makePermission() -> MicrophonePermission {
        MicrophonePermission(
            currentStatus: { self.status },
            requestAccess: {
                self.requestCount += 1
                return await withCheckedContinuation { self.pendingRequest = $0 }
            },
            openURL: {
                self.openedURLs.append($0)
                return true
            },
            appNotifications: appNotifications,
            workspaceNotifications: workspaceNotifications
        )
    }

    /// Waits for the request to reach the fake prompt, then answers it.
    func answer(granted: Bool) async {
        while pendingRequest == nil { await Task.yield() }
        status = granted ? .authorized : .denied
        pendingRequest?.resume(returning: granted)
        pendingRequest = nil
    }
}

@MainActor
struct MicrophonePermissionTests {
    nonisolated static let allStatuses: [AVAuthorizationStatus] = [
        .notDetermined, .authorized, .denied, .restricted,
    ]

    @Test(arguments: allStatuses)
    func reportsTheSystemStatusWithoutPrompting(status: AVAuthorizationStatus) {
        let system = FakeMicrophoneSystem(status)
        let permission = system.makePermission()
        #expect(permission.status == status)
        #expect(system.requestCount == 0)
    }

    @Test(arguments: [AVAuthorizationStatus.authorized, .denied, .restricted])
    func doesNotRequestOnceDetermined(status: AVAuthorizationStatus) async {
        let system = FakeMicrophoneSystem(status)
        await system.makePermission().request()
        #expect(system.requestCount == 0)
    }

    @Test(arguments: [true, false])
    func requestUpdatesStatusFromTheAnswer(granted: Bool) async {
        let system = FakeMicrophoneSystem(.notDetermined)
        let permission = system.makePermission()

        let request = Task { await permission.request() }
        await system.answer(granted: granted)
        await request.value

        #expect(permission.status == (granted ? .authorized : .denied))
        #expect(!permission.isRequesting)
        #expect(system.requestCount == 1)
    }

    @Test func ignoresASecondRequestWhileOneIsInProgress() async {
        let system = FakeMicrophoneSystem(.notDetermined)
        let permission = system.makePermission()

        let first = Task { await permission.request() }
        while system.pendingRequest == nil { await Task.yield() }
        #expect(permission.isRequesting)

        await permission.request()
        #expect(system.requestCount == 1)

        await system.answer(granted: true)
        await first.value
    }

    @Test func refreshPicksUpAnExternalChange() {
        let system = FakeMicrophoneSystem(.denied)
        let permission = system.makePermission()
        system.status = .authorized
        permission.refresh()
        #expect(permission.status == .authorized)
    }

    @Test func refreshesWhenAMenuOpensOrTheActiveAppChanges() {
        let system = FakeMicrophoneSystem(.notDetermined)
        let permission = system.makePermission()

        system.status = .denied
        system.appNotifications.post(name: NSMenu.didBeginTrackingNotification, object: nil)
        #expect(permission.status == .denied)

        system.status = .authorized
        system.workspaceNotifications.post(
            name: NSWorkspace.didActivateApplicationNotification, object: nil
        )
        #expect(permission.status == .authorized)
    }

    @Test func openSettingsOpensTheMicrophonePane() {
        let system = FakeMicrophoneSystem(.denied)
        #expect(system.makePermission().openSettings())
        #expect(system.openedURLs == [MicrophonePermission.settingsURL])
    }

    @Test func menuShowsStatusOnlyWhenNotAuthorized() {
        #expect(MenuBarContent.microphoneTitle(for: .authorized) == nil)
        #expect(MenuBarContent.microphoneTitle(for: .notDetermined) == "Microphone: Not Set Up")
        #expect(MenuBarContent.microphoneTitle(for: .denied) == "Microphone: Off")
        #expect(MenuBarContent.microphoneTitle(for: .restricted) == "Microphone: Restricted")
    }
}
