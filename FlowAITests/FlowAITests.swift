import Foundation
import Testing
@testable import FlowAI

struct FlowAITests {
    @Test func testsRunInsideTheApp() {
        #expect(Bundle.main.bundleIdentifier == "com.kaziabid.FlowAI")
    }
}
