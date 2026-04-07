import SwiftUI
import UniformTypeIdentifiers

struct WorkspaceTabView: View {
    let tab: AppTabConfig

    @ObservedObject private var appConfigEngine = AppConfigEngine.shared
    @ObservedObject private var auth = MicrosoftAuthService.shared
    @ObservedObject private var library = LibraryService.shared

    @State private var draggedPanelId: UUID?
    @State private var isAddingMicrosoftAccount = false
    @State private var addPanelError: String?

    private var panels: [WorkspacePanelConfig] {
        let result = appConfigEngine.panels(for: tab.id)
        print("📋 WorkspaceTabView: Tab '\(tab.title)' has \(result.count) panels")
        return result
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Menu {
                        Button("Apple Calendar") {
                            appConfigEngine.addPanel(to: tab.id, panelType: .appleCalendar, displayName: "Apple Calendar", provider: .apple, accountIdentifier: "apple-calendar")
                        }
                        Button("Apple Reminders") {
                            appConfigEngine.addPanel(to: tab.id, panelType: .appleReminders, displayName: "Apple Reminders", provider: .apple, accountIdentifier: "apple-reminders")
                        }
                        Button("Apple Mail") {
                            appConfigEngine.addPanel(to: tab.id, panelType: .appleMail, displayName: "Apple Mail", provider: .apple, accountIdentifier: "apple-mail")
                        }
                        Menu("Microsoft Email") {
                            Button(isAddingMicrosoftAccount ? "Connecting..." : "Connect New Microsoft Account") {
                                Task { await addNewMicrosoftPanel() }
                            }
                            .disabled(isAddingMicrosoftAccount)

                            Divider()

                            ForEach(auth.accounts) { account in
                                Button(account.displayName) {
                                    appConfigEngine.addPanel(
                                        to: tab.id,
                                        panelType: .microsoftEmail,
                                        displayName: account.displayName,
                                        provider: .microsoft,
                                        accountIdentifier: account.id
                                    )
                                }
                            }
                            if auth.accounts.isEmpty {
                                Text("No connected Microsoft accounts yet")
                            }
                        }
                        Button("Custom Widget Board") {
                            appConfigEngine.addPanel(to: tab.id, panelType: .customWidgetBoard, displayName: "Custom Widgets")
                        }

                        if !library.items.filter({ $0.kind == .panel }).isEmpty {
                            Divider()
                            Menu("From Library") {
                                ForEach(library.items.filter { $0.kind == .panel }) { item in
                                    Button(item.name) {
                                        do {
                                            try appConfigEngine.importPanelConfigV2(jsonText: item.rawJSON, fallbackTabId: tab.id)
                                            library.markUsed(id: item.id)
                                            addPanelError = nil
                                        } catch {
                                            addPanelError = error.localizedDescription
                                        }
                                    }
                                }
                            }
                        }
                    } label: {
                        Label("Add Panel", systemImage: "plus")
                            .font(.subheadline.weight(.semibold))
                    }

                    Spacer()
                }

                if let addPanelError {
                    Text(addPanelError)
                        .font(.caption)
                        .foregroundStyle(.red)
                }

                if panels.isEmpty {
                    ContentUnavailableView(
                        "No Panels Yet",
                        systemImage: "square.stack.3d.up",
                        description: Text("Use Add Panel to compose this tab with email, calendar, reminders, and more.")
                    )
                } else {
                    ForEach(panels) { panel in
                        NavigationLink {
                            panelDestination(for: panel)
                        } label: {
                            panelCard(for: panel)
                                .opacity(1.0)
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button {
                                exportPanelToLibrary(panel)
                            } label: {
                                Label("Save Panel to Library", systemImage: "books.vertical")
                            }
                        }
                        .onDrag {
                            draggedPanelId = panel.id
                            return NSItemProvider(object: panel.id.uuidString as NSString)
                        }
                        .onDrop(of: [UTType.text], delegate: WorkspacePanelDropDelegate(
                            tabId: tab.id,
                            targetPanel: panel,
                            draggedPanelId: $draggedPanelId,
                            engine: appConfigEngine
                        ))
                    }
                }
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
        .navigationBarBackButtonHidden(true)
        .onDrop(of: [UTType.text], isTargeted: nil) { _ in
            draggedPanelId = nil
            return true
        }
    }

    @ViewBuilder
    private func panelDestination(for panel: WorkspacePanelConfig) -> some View {
        switch panel.panelType {
        case .microsoftEmail:
            EmailScreenView(navigationTitle: panel.displayName, accountIdentifier: panel.accountIdentifier)
        case .appleCalendar:
            AppleCalendarPanelDetailView(title: panel.displayName)
        case .appleReminders:
            AppleRemindersPanelDetailView(title: panel.displayName)
        case .appleMail:
            AppleMailPanelDetailView(title: panel.displayName)
        case .healthSummary:
            HealthSummaryPanelDetailView(title: panel.displayName)
        case .customWidgetBoard:
            ContentView()
        }
    }

    @ViewBuilder
    private func panelCard(for panel: WorkspacePanelConfig) -> some View {
        switch panel.panelType {
        case .microsoftEmail:
            MicrosoftEmailPreviewCard(title: panel.displayName, accountIdentifier: panel.accountIdentifier)
        case .appleCalendar:
            AppleCalendarPreviewCard(title: panel.displayName)
        case .appleReminders:
            AppleRemindersPreviewCard(title: panel.displayName)
        case .appleMail:
            WorkspaceSimplePanelCard(title: panel.displayName, subtitle: "Apple Mail (integration pending)")
        case .healthSummary:
            HealthSummaryPreviewCard(title: panel.displayName)
        case .customWidgetBoard:
            WorkspaceSimplePanelCard(title: panel.displayName, subtitle: "Custom Widgets")
        }
    }

    private func addNewMicrosoftPanel() async {
        isAddingMicrosoftAccount = true
        defer { isAddingMicrosoftAccount = false }

        do {
            let account = try await auth.signInNewAccount()
            appConfigEngine.addPanel(
                to: tab.id,
                panelType: .microsoftEmail,
                displayName: account.displayName,
                provider: .microsoft,
                accountIdentifier: account.id
            )
            addPanelError = nil
        } catch {
            addPanelError = error.localizedDescription
        }
    }

    private func exportPanelToLibrary(_ panel: WorkspacePanelConfig) {
        let panelConfig = PanelConfigV2(
            schemaVersion: "2.0",
            panelId: panel.id.uuidString,
            tabId: tab.id.uuidString,
            name: panel.displayName,
            aliases: panel.aliases,
            source: PanelSourceV2(
                provider: panel.provider?.rawValue ?? "custom",
                resource: mapResource(panel.panelType),
                accountId: panel.accountIdentifier,
                query: nil
            ),
            preview: [:],
            detail: [:],
            interaction: [:],
            style: [:],
            motion: [:],
            capabilities: [:]
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]

        do {
            let data = try encoder.encode(panelConfig)
            guard let json = String(data: data, encoding: .utf8) else { return }
            library.addItem(name: panel.displayName, kind: .panel, schemaVersion: "2.0", rawJSON: json)
            addPanelError = nil
        } catch {
            addPanelError = "Failed to export panel: \(error.localizedDescription)"
        }
    }

    private func mapResource(_ type: WorkspacePanelType) -> String {
        switch type {
        case .microsoftEmail: return "mail.messages"
        case .appleCalendar: return "calendar.events"
        case .appleReminders: return "reminders.tasks"
        case .healthSummary: return "health.summary"
        case .appleMail: return "mail.messages"
        case .customWidgetBoard: return "custom.widgetBoard"
        }
    }
}

private struct WorkspaceSimplePanelCard: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.headline)
            Text(subtitle)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text("Tap to open")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}

private struct WorkspacePreviewContainer<Content: View>: View {
    let title: String
    let content: Content

    init(title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.headline)

            content

            Text("Tap to open")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}

private struct MicrosoftEmailPreviewCard: View {
    let title: String
    let accountIdentifier: String?

    private let graph = MicrosoftGraphService.shared
    @State private var messages: [MicrosoftMessage] = []
    @State private var stateText: String?

    var body: some View {
        WorkspacePreviewContainer(title: title) {
            if let stateText {
                Text(stateText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(messages.prefix(3)) { message in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(message.from?.emailAddress.name ?? message.from?.emailAddress.address ?? "Unknown")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                            Text((message.subject?.isEmpty == false ? message.subject! : "(No Subject)"))
                                .font(.subheadline)
                                .lineLimit(1)
                        }
                        Divider()
                    }
                }
            }
        }
        .task { await load() }
    }

    private func load() async {
        guard graph.hasAccessToken(for: accountIdentifier) else {
            stateText = "Not connected"
            messages = []
            return
        }
        do {
            let folders = try await graph.fetchMailFolders(accountId: accountIdentifier)
            guard let inboxId = folders.first(where: { $0.displayName.lowercased() == "inbox" })?.id ?? folders.first?.id else {
                stateText = "No folders"
                messages = []
                return
            }
            let fetched = try await graph.fetchMessages(folderId: inboxId, top: 4, accountId: accountIdentifier)
            messages = fetched
            stateText = fetched.isEmpty ? "No recent messages" : nil
        } catch {
            stateText = "Preview unavailable"
            messages = []
        }
    }
}

private struct AppleCalendarPreviewCard: View {
    let title: String
    @StateObject private var integration = IntegrationManager.shared
    @State private var events: [EventData] = []
    @State private var stateText: String?

    var body: some View {
        WorkspacePreviewContainer(title: title) {
            if let stateText {
                Text(stateText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(events.prefix(3), id: \.id) { event in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(event.title)
                                .font(.subheadline)
                                .lineLimit(1)
                            Text(event.calendarName)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        Divider()
                    }
                }
            }
        }
        .task { await load() }
    }

    private func load() async {
        guard integration.isCalendarAuthorized else {
            stateText = "Calendar permission needed"
            events = []
            return
        }

        let points = integration.fetchCalendarEvents(limit: 4)
        events = points.compactMap { point in
            if case .event(let event) = point.value { return event }
            return nil
        }
        stateText = events.isEmpty ? "No upcoming events" : nil
    }
}

private struct AppleRemindersPreviewCard: View {
    let title: String
    @StateObject private var integration = IntegrationManager.shared
    @State private var tasks: [TaskData] = []
    @State private var stateText: String?

    var body: some View {
        WorkspacePreviewContainer(title: title) {
            if let stateText {
                Text(stateText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(tasks.prefix(3), id: \.id) { task in
                        HStack(spacing: 8) {
                            Image(systemName: task.isCompleted ? "checkmark.circle.fill" : "circle")
                                .font(.caption)
                                .foregroundStyle(task.isCompleted ? .green : .secondary)
                            Text(task.title)
                                .font(.subheadline)
                                .lineLimit(1)
                        }
                        Divider()
                    }
                }
            }
        }
        .task { await load() }
    }

    private func load() async {
        guard integration.isRemindersAuthorized else {
            stateText = "Reminders permission needed"
            tasks = []
            return
        }

        let points = await integration.fetchReminders(limit: 4)
        tasks = points.compactMap { point in
            if case .task(let task) = point.value { return task }
            return nil
        }
        stateText = tasks.isEmpty ? "No reminders" : nil
    }
}

private struct HealthSummaryPreviewCard: View {
    let title: String
    @StateObject private var integration = IntegrationManager.shared
    @State private var subtitle = "Tap to open"

    var body: some View {
        WorkspacePreviewContainer(title: title) {
            Text(subtitle)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .task {
            if integration.isHealthAuthorized {
                let steps = await integration.fetchSteps()
                if let first = steps.first, case .number(let n) = first.value {
                    subtitle = "Steps today: \(Int(n))"
                } else {
                    subtitle = "No health data"
                }
            } else {
                subtitle = "Health permission needed"
            }
        }
    }
}

private struct WorkspacePanelDropDelegate: DropDelegate {
    let tabId: UUID
    let targetPanel: WorkspacePanelConfig
    @Binding var draggedPanelId: UUID?
    let engine: AppConfigEngine

    func dropEntered(info: DropInfo) {
        guard let dragged = draggedPanelId, dragged != targetPanel.id else { return }
        engine.movePanel(in: tabId, from: dragged, to: targetPanel.id)
    }

    func performDrop(info: DropInfo) -> Bool {
        draggedPanelId = nil
        return true
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        DropProposal(operation: .move)
    }
}

private struct AppleMailPanelDetailView: View {
    let title: String
    var body: some View {
        ContentUnavailableView(title, systemImage: "envelope", description: Text("Apple Mail integration scaffolded; mailbox read wiring is next."))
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
                    ContentUnavailableView("Calendar Permission Needed", systemImage: "calendar.badge.exclamationmark", description: Text("Allow Calendar access to show events."))
                    Button("Allow Calendar Access") {
                        Task {
                            try? await integration.requestCalendarAccess()
                            events = integration.fetchCalendarEvents(limit: 50)
                        }
                    }
                    .buttonStyle(.borderedProminent)
                }
            } else {
                List {
                    ForEach(events) { point in
                        if case .event(let event) = point.value {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(event.title).font(.headline)
                                Text(event.calendarName).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                .listStyle(.plain)
            }
        }
        .navigationTitle(title)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button(action: refreshEvents) {
                        Label("Refresh", systemImage: "arrow.clockwise")
                    }
                    
                    Button(action: openCalendarApp) {
                        Label("Open Calendar App", systemImage: "calendar.badge.plus")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .task {
            await loadEvents()
        }
    }
    
    private func refreshEvents() {
        Task {
            await loadEvents()
        }
    }
    
    private func loadEvents() async {
        if integration.isCalendarAuthorized {
            let points = integration.fetchCalendarEvents(limit: 50)
            print("📅 Calendar: Fetched \(points.count) event(s)")
            events = points
            print("📅 Calendar: Syncing to platform...")
            await PlatformBridgeService.shared.syncCalendarEvents(points)
            print("📅 Calendar: Sync complete")
        }
    }
    
    private func openCalendarApp() {
        if let url = URL(string: "calshow://") {
            UIApplication.shared.open(url)
        }
    }
}

private struct AppleRemindersPanelDetailView: View {
    let title: String
    @StateObject private var integration = IntegrationManager.shared
    @State private var reminders: [DataPoint] = []

    var body: some View {
        Group {
            if !integration.isRemindersAuthorized {
                VStack(spacing: 12) {
                    ContentUnavailableView("Reminders Permission Needed", systemImage: "checklist", description: Text("Allow Reminders access to show tasks."))
                    Button("Allow Reminders Access") {
                        Task {
                            try? await integration.requestRemindersAccess()
                            reminders = await integration.fetchReminders(limit: 100)
                        }
                    }
                    .buttonStyle(.borderedProminent)
                }
            } else {
                List {
                    ForEach(reminders) { point in
                        if case .task(let task) = point.value {
                            HStack {
                                Image(systemName: task.isCompleted ? "checkmark.circle.fill" : "circle")
                                Text(task.title)
                            }
                        }
                    }
                }
                .listStyle(.plain)
            }
        }
        .navigationTitle(title)
        .task {
            if integration.isRemindersAuthorized {
                let points = await integration.fetchReminders(limit: 100)
                reminders = points
                await PlatformBridgeService.shared.syncTasks(points)
            }
        }
    }
}

private struct HealthSummaryPanelDetailView: View {
    let title: String
    @StateObject private var integration = IntegrationManager.shared
    @State private var steps: [DataPoint] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !integration.isHealthAuthorized {
                ContentUnavailableView("Health Permission Needed", systemImage: "heart.text.square", description: Text("Allow Health access to show your summary."))
                Button("Allow Health Access") {
                    Task {
                        try? await integration.requestHealthAccess()
                        steps = await integration.fetchSteps()
                    }
                }
                .buttonStyle(.borderedProminent)
            } else {
                Text("Today")
                    .font(.headline)
                if let first = steps.first, case .number(let value) = first.value {
                    Text("Steps: \(Int(value))")
                } else {
                    Text("No step data")
                }
            }
            Spacer()
        }
        .padding()
        .navigationTitle(title)
        .task {
            if integration.isHealthAuthorized { steps = await integration.fetchSteps() }
        }
    }
}
