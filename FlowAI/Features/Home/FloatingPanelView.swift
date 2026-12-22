import SwiftUI

struct FloatingPanelView: View {
    static let size = CGSize(width: 320, height: 160)

    var body: some View {
        VStack(spacing: 8) {
            Text("FlowAI")
                .font(.largeTitle)
            Text("Ready")
                .foregroundStyle(.secondary)
        }
        .frame(width: Self.size.width, height: Self.size.height)
    }
}
