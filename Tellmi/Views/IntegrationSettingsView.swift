import SwiftUI

struct IntegrationSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var auth = MicrosoftAuthService.shared
    @StateObject private var appConfigEngine = AppConfigEngine.shared
    @StateObject private var integration = IntegrationManager.shared

    @State private var isAddingMicrosoft = false
    @State private var errorMessage: String?
    @State private var newTabName = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Microsoft Accounts") {
                    Button(isAddingMicrosoft ? "Adding..." : "Add Microsoft Account") {
                        Task { await addMicrosoftAccount() }
                    }
                    .disabled(isAddingMicrosoft)

                    if auth.accounts.isEmpty {
                        Text("No Microsoft accounts connected")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(auth.accounts) { account in
                            HStack {
                                Text(account.displayName)
                                Spacer()
                                Text("\(String(account.id.prefix(6)))...")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                Section("Apple Permissions") {
                    PermissionRow(title: "Calendar", isGranted: integration.isCalendarAuthorized) {
                        try? await integration.requestCalendarAccess()
                    }
                    PermissionRow(title: "Reminders", isGranted: integration.isRemindersAuthorized) {
                        try? await integration.requestRemindersAccess()
                    }
                    PermissionRow(title: "Health", isGranted: integration.isHealthAuthorized) {
                        try? await integration.requestHealthAccess()
                    }
                }

                Section("Create Custom Tab") {
                    TextField("Tab name (e.g., Health)", text: $newTabName)
                    Button("Create Tab") {
                        appConfigEngine.addCustomTab(name: newTabName, icon: "heart.text.square")
                        newTabName = ""
                    }
                    .disabled(newTabName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }

                if let errorMessage {
                    Section {
                        Text(errorMessage)
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle("Integrations")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func addMicrosoftAccount() async {
        isAddingMicrosoft = true
        defer { isAddingMicrosoft = false }

        do {
            let account = try await auth.signInNewAccount()
            appConfigEngine.addEmailPanel(
                displayName: account.displayName,
                provider: .microsoft,
                accountIdentifier: account.id
            )
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

private struct PermissionRow: View {
    let title: String
    let isGranted: Bool
    let request: () async -> Void

    var body: some View {
        HStack {
            Text(title)
            Spacer()
            if isGranted {
                Label("Granted", systemImage: "checkmark.circle.fill")
                    .font(.caption)
                    .foregroundStyle(.green)
            } else {
                Button("Allow") {
                    Task { await request() }
                }
                .font(.caption)
            }
        }
    }
}
