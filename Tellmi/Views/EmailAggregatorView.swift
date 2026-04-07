import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct EmailAggregatorView: View {
    @StateObject private var appConfigEngine = AppConfigEngine.shared
    @StateObject private var auth = MicrosoftAuthService.shared
    @State private var draggedPanelId: UUID?
    @State private var isAddingAccount = false
    @State private var addAccountError: String?

    private var panels: [EmailPanelConfig] {
        appConfigEngine.appConfig.emailPanels.filter { $0.isEnabled }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Button {
                        Task { await addMicrosoftAccount() }
                    } label: {
                        Label(isAddingAccount ? "Adding..." : "Add Account", systemImage: "plus")
                            .font(.subheadline.weight(.semibold))
                    }
                    .disabled(isAddingAccount)

                    Spacer()
                }

                if let addAccountError {
                    Text(addAccountError)
                        .font(.caption)
                        .foregroundStyle(.red)
                }

                ForEach(panels) { panel in
                    NavigationLink {
                        panelDestination(for: panel)
                    } label: {
                        EmailPanelCard(panel: panel)
                            .opacity(1.0)
                    }
                    .buttonStyle(.plain)
                    .onDrag {
                        draggedPanelId = panel.id
                        return NSItemProvider(object: panel.id.uuidString as NSString)
                    }
                    .onDrop(of: [UTType.text], delegate: EmailPanelDropDelegate(
                        targetPanel: panel,
                        draggedPanelId: $draggedPanelId,
                        engine: appConfigEngine
                    ))
                }
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
        .onDrop(of: [UTType.text], isTargeted: nil) { _ in
            draggedPanelId = nil
            return true
        }
        .onChange(of: panels.map(\.id)) { _, _ in
            draggedPanelId = nil
        }
        .simultaneousGesture(
            TapGesture().onEnded {
                UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
            }
        )
    }

    @ViewBuilder
    private func panelDestination(for panel: EmailPanelConfig) -> some View {
        switch panel.provider {
        case .microsoft:
            EmailScreenView(navigationTitle: panel.displayName, accountIdentifier: panel.accountIdentifier)
        case .apple:
            if panel.accountIdentifier.lowercased().contains("calendar") {
                AppleCalendarPanelDetailView(title: panel.displayName)
            } else {
                AppleMailPanelDetailView(title: panel.displayName)
            }
        case .other:
            OtherProviderPanelDetailView(title: panel.displayName)
        }
    }

    private func addMicrosoftAccount() async {
        isAddingAccount = true
        defer { isAddingAccount = false }

        do {
            let account = try await auth.signInNewAccount()
            appConfigEngine.addEmailPanel(
                displayName: account.displayName,
                provider: .microsoft,
                accountIdentifier: account.id
            )
            addAccountError = nil
        } catch {
            addAccountError = error.localizedDescription
        }
    }
}

private struct AppleMailPanelDetailView: View {
    let title: String

    var body: some View {
        ContentUnavailableView(
            "\(title)",
            systemImage: "envelope",
            description: Text("Apple Mail data access is not wired yet in Tellmi. We can connect this in the next integration pass.")
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground))
    }
}

private struct AppleCalendarPanelDetailView: View {
    let title: String
    @StateObject private var integration = IntegrationManager.shared
    @State private var events: [DataPoint] = []

    var body: some View {
        Group {
            if !integration.isCalendarAuthorized {
                VStack(spacing: 12) {
                    ContentUnavailableView(
                        "Calendar Permission Needed",
                        systemImage: "calendar.badge.exclamationmark",
                        description: Text("Allow Calendar access to show Apple Calendar events.")
                    )

                    Button("Allow Calendar Access") {
                        Task {
                            try? await integration.requestCalendarAccess()
                            events = integration.fetchCalendarEvents(limit: 50)
                        }
                    }
                    .buttonStyle(.borderedProminent)
                }
            } else if events.isEmpty {
                ContentUnavailableView(
                    "No Upcoming Events",
                    systemImage: "calendar",
                    description: Text("No upcoming events were found.")
                )
            } else {
                List {
                    ForEach(events) { point in
                        if case .event(let event) = point.value {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(event.title)
                                    .font(.headline)
                                Text(event.calendarName)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Text(event.startDate, style: .date)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }
                .listStyle(.plain)
            }
        }
        .navigationTitle(title)
        .task {
            if integration.isCalendarAuthorized {
                events = integration.fetchCalendarEvents(limit: 50)
            }
        }
        .background(Color(.systemGroupedBackground))
    }
}

private struct OtherProviderPanelDetailView: View {
    let title: String

    var body: some View {
        ContentUnavailableView(
            "\(title)",
            systemImage: "tray",
            description: Text("This provider is not connected yet.")
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground))
    }
}

private struct EmailPanelDropDelegate: DropDelegate {
    let targetPanel: EmailPanelConfig
    @Binding var draggedPanelId: UUID?
    let engine: AppConfigEngine

    func dropEntered(info: DropInfo) {
        guard let draggedId = draggedPanelId, draggedId != targetPanel.id else { return }
        engine.moveEmailPanel(from: draggedId, to: targetPanel.id)
    }

    func performDrop(info: DropInfo) -> Bool {
        draggedPanelId = nil
        return true
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        DropProposal(operation: .move)
    }

    func dropExited(info: DropInfo) {
        // no-op
    }
}

private struct EmailPanelCard: View {
    let panel: EmailPanelConfig
    @StateObject private var appConfigEngine = AppConfigEngine.shared
    private let graph = MicrosoftGraphService.shared

    @State private var previewMessages: [MicrosoftMessage] = []
    @State private var isLoading = false
    @State private var statusText = ""

    private var providerColor: Color {
        switch panel.provider {
        case .microsoft: return .blue
        case .apple: return .orange
        case .other: return .purple
        }
    }

    private var providerName: String {
        switch panel.provider {
        case .microsoft: return "Microsoft"
        case .apple: return "Apple"
        case .other: return "Other"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                EditableTitleView(text: panel.displayName, font: .headline) { newName in
                    appConfigEngine.renameEmailPanel(panelId: panel.id, to: newName)
                }

                Spacer()

                Text(providerName)
                    .font(.caption)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(providerColor.opacity(0.15))
                    .foregroundStyle(providerColor)
                    .clipShape(Capsule())
            }

            if isLoading {
                HStack {
                    ProgressView()
                    Text("Loading preview…")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } else if !statusText.isEmpty {
                Text(statusText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(previewMessages.prefix(4)) { message in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(message.from?.emailAddress.name ?? message.from?.emailAddress.address ?? "Unknown")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)

                            Text((message.subject ?? "(No Subject)").trimmingCharacters(in: .whitespacesAndNewlines))
                                .font(.subheadline)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 4)

                        Divider()
                    }
                }
            }
            .frame(height: 140)

            Text("Tap to open full view")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding()
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.06), radius: 8, x: 0, y: 3)
        .task {
            await loadPreview()
        }
    }

    private func loadPreview() async {
        isLoading = true
        defer { isLoading = false }

        switch panel.provider {
        case .microsoft:
            if !graph.hasAccessToken(for: panel.accountIdentifier) {
                statusText = "Not connected"
                previewMessages = []
                return
            }

            do {
                let folders = try await graph.fetchMailFolders(accountId: panel.accountIdentifier)
                let inbox = folders.first(where: { $0.displayName.lowercased() == "inbox" }) ?? folders.first
                guard let inboxId = inbox?.id else {
                    statusText = "No folders found"
                    previewMessages = []
                    return
                }
                previewMessages = try await graph.fetchMessages(folderId: inboxId, top: 8, accountId: panel.accountIdentifier)
                statusText = "Last synced just now"
            } catch {
                statusText = error.localizedDescription
                previewMessages = []
            }

        case .apple:
            if panel.accountIdentifier.lowercased().contains("calendar") {
                let integration = IntegrationManager.shared
                if !integration.isCalendarAuthorized {
                    statusText = "Calendar permission needed"
                    previewMessages = []
                    return
                }
                let events = integration.fetchCalendarEvents(limit: 4)
                if events.isEmpty {
                    statusText = "No upcoming calendar events"
                    previewMessages = []
                } else {
                    previewMessages = events.compactMap { point in
                        guard case .event(let event) = point.value else { return nil }
                        return MicrosoftMessage(
                            id: event.id,
                            subject: event.title,
                            bodyPreview: event.calendarName,
                            receivedDateTime: event.startDate,
                            sentDateTime: event.endDate,
                            isRead: true,
                            from: MicrosoftSender(emailAddress: MicrosoftEmailAddress(name: "Calendar", address: "")),
                            toRecipients: nil,
                            webLink: nil
                        )
                    }
                    statusText = "Upcoming from Apple Calendar"
                }
            } else {
                statusText = "Apple Mail integration pending (panel scaffolding ready)"
                previewMessages = []
            }

        case .other:
            statusText = "Provider not connected"
            previewMessages = []
        }
    }
}
