import SwiftUI

struct CalendarAggregatorView: View {
    @StateObject private var integration = IntegrationManager.shared
    @StateObject private var auth = MicrosoftAuthService.shared

    @State private var appleEvents: [DataPoint] = []

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                calendarPanel

                ForEach(auth.accounts) { account in
                    providerPanel(
                        title: "\(account.displayName) Calendar",
                        subtitle: "Microsoft calendar panel scaffolded (integration next)."
                    )
                }
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
        .task {
            if integration.isCalendarAuthorized {
                appleEvents = integration.fetchCalendarEvents(limit: 6)
            }
        }
    }

    private var calendarPanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Apple Calendar")
                .font(.headline)

            if !integration.isCalendarAuthorized {
                Button("Allow Calendar Access") {
                    Task {
                        try? await integration.requestCalendarAccess()
                        appleEvents = integration.fetchCalendarEvents(limit: 6)
                    }
                }
                .buttonStyle(.borderedProminent)
            } else if appleEvents.isEmpty {
                Text("No upcoming events")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(appleEvents.prefix(4)) { point in
                    if case .event(let event) = point.value {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(event.title)
                                .font(.subheadline)
                            Text(event.calendarName)
                                .font(.caption)
                                .foregroundStyle(.secondary)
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
