import SwiftUI

struct ContentView: View {
    var body: some View {
        VStack(spacing: 8) {
            Text("FlowAI")
                .font(.largeTitle)
            Text("Project foundation is ready.")
                .foregroundStyle(.secondary)
        }
        .frame(minWidth: 360, minHeight: 220)
        .padding()
    }
}
