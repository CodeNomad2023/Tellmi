import SwiftUI

struct CustomTabWorkspaceView: View {
    let tab: AppTabConfig

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                Text(tab.displayName)
                    .font(.headline)
                Text("Custom workspace: add widgets via chat and integrations via Settings.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
            .background(Color(.secondarySystemBackground))

            ContentView()
        }
    }
}
