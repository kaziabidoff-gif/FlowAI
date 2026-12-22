import ApplicationServices
import Foundation
import Testing
@testable import FlowAI

struct FocusKindTests {
    @Test func classifiesWhatHasFocus() {
        #expect(FocusProbe.kind(role: kAXTextAreaRole, subrole: nil, canMoveCursor: false) == .text)
        #expect(FocusProbe.kind(role: kAXGroupRole, subrole: nil, canMoveCursor: true) == .text)
        #expect(FocusProbe.kind(role: kAXTextFieldRole, subrole: kAXSecureTextFieldSubrole, canMoveCursor: true) == .secure)
        #expect(FocusProbe.kind(role: kAXOutlineRole, subrole: nil, canMoveCursor: false) == .notText)
        #expect(FocusProbe.kind(role: kAXWindowRole, subrole: nil, canMoveCursor: false) == .unknown)
        #expect(FocusProbe.kind(role: "AXWebArea", subrole: nil, canMoveCursor: false) == .unknown)
    }
}

struct IndicatorPlacementTests {
    private let size = CGSize(width: 380, height: 100)
    private let main = CGRect(x: 0, y: 0, width: 1440, height: 900)
    private let second = CGRect(x: 1440, y: 0, width: 1920, height: 1080)

    private func origin(_ anchor: CGPoint?, screens: [CGRect]? = nil) -> CGPoint {
        IndicatorPlacement.frame(anchor: anchor, size: size, screens: screens ?? [main, second]).origin
    }

    @Test func keepsTheChosenSpotOnEitherDisplay() {
        #expect(origin(nil) == CGPoint(x: 530, y: 24))
        #expect(origin(CGPoint(x: 100, y: 300)) == CGPoint(x: 100, y: 300))
        #expect(origin(CGPoint(x: 2000, y: 500)) == CGPoint(x: 2000, y: 500))
    }

    @Test func staysOnScreen() {
        #expect(origin(CGPoint(x: -100, y: 860), screens: [main]) == CGPoint(x: 0, y: 800))
        // The display it was on has been unplugged.
        #expect(origin(CGPoint(x: 2000, y: 500), screens: [main]) == CGPoint(x: 530, y: 24))
    }

    @Test func remembersThePosition() throws {
        let name = "FlowAITests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }

        #expect(IndicatorPlacement.load(from: defaults) == nil)
        IndicatorPlacement.save(CGPoint(x: 12, y: 34), to: defaults)
        #expect(IndicatorPlacement.load(from: defaults) == CGPoint(x: 12, y: 34))
    }
}
