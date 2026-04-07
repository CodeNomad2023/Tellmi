import SwiftUI

struct TasksAggregatorView: View {
    @StateObject private var integration = IntegrationManager.shared
    @StateObject private var auth = MicrosoftAuthService.shared

    @State private var reminders: [DataPoint] = []

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                remindersPanel

                ForEach(auth.accounts) { account in
                    providerPanel(
                        title: "\(account.displayName) Tasks",
                        subtitle: "Microsoft To Do panel scaffolded (integration next)."
                    )
                }
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
        .task {
            if integration.isRemindersAuthorized {
                reminders = await integration.fetchReminders(limit: 8)
            }
        }
    }

    private var remindersPanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Apple Reminders")
                .font(.headline)

            if !integration.isRemindersAuthorized {
                Button("Allow Reminders Access") {
                    Task {
                        try? await integration.requestRemindersAccess()
                        reminders = await integration.fetchReminders(limit: 8)
                    }
                }
                .buttonStyle(.borderedProminent)
            } else if reminders.isEmpty {
                Text("No reminders")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(reminders.prefix(5)) { point in
                    if case .task(let task) = point.value {
                        HStack {
                            Image(systemName: task.isCompleted ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(task.isCompleted ? .green : .secondary)
                            Text(task.title)
                                .font(.subheadline)
                            Spacer()
                        }
                        Divider()
                    }
                }
            }
        }
        .padding()
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private func providerPanel(title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.headline)
            Text(subtitle)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}
