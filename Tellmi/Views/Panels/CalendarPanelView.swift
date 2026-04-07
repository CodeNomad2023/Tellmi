//
//  CalendarPanelView.swift
//  Tellmi
//
//  Microsoft Calendar panel - config-driven architecture
//  Follows OneDrive/Email pattern: DataListRow + template
//

import SwiftUI

struct CalendarPanelView: View {
    let panel: AppletPanel
    
    @ObservedObject private var authService = MicrosoftAuthService.shared
    @ObservedObject private var registry = PanelRegistry.shared
    @State private var events: [Any] = []
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var selectedEventId: String?
    @State private var showingDetail = false
    
    private let graphService = MicrosoftGraphService.shared
    
    private var currentPanel: AppletPanel {
        registry.panels[panel.id] ?? panel
    }
    
    private var displayTitle: String {
        if let accountName = currentPanel.config.accountName, !accountName.isEmpty {
            return "\(accountName) Calendar"
        }
        return currentPanel.config.title
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Text(displayTitle)
                    .font(.system(size: 20, weight: .bold))
                
                Spacer()
                
                if isLoading {
                    ProgressView()
                        .scaleEffect(0.8)
                }
            }
            .padding(.horizontal)
            
            Divider()
            
            // Auth check
            if !authService.isAuthenticated {
                VStack(spacing: 16) {
                    Image(systemName: "calendar.badge.exclamationmark")
                        .font(.system(size: 48))
                        .foregroundColor(.gray)
                    Text("Connect Microsoft Account")
                        .font(.headline)
                    Text("Sign in to view your calendar events")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                    
                    Button("Connect Account") {
                        Task {
                            if let account = try? await authService.signInNewAccount(displayName: "Microsoft Account") {
                                // Bind this panel to the new account
                                var updatedConfig = currentPanel.config
                                updatedConfig.accountId = account.id
                                updatedConfig.accountName = account.displayName
                                registry.update(panelId: panel.id, config: updatedConfig)
                            }
                            await loadEvents()
                        }
                    }
                    .buttonStyle(.borderedProminent)
                }
                .padding(40)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let error = errorMessage {
                VStack(spacing: 16) {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.system(size: 48))
                        .foregroundColor(.orange)
                    Text("Error Loading Events")
                        .font(.headline)
                    Text(error)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                    
                    Button("Retry") {
                        Task { await loadEvents() }
                    }
                    .buttonStyle(.bordered)
                }
                .padding(40)
            } else if events.isEmpty && !isLoading {
                VStack(spacing: 16) {
                    Image(systemName: "calendar.badge.checkmark")
                        .font(.system(size: 48))
                        .foregroundColor(.green)
                    Text("No Events")
                        .font(.headline)
                    Text("No calendar events in the next 7 days")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(40)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(events.indices, id: \.self) { index in
                            DataListRow(
                                item: events[index],
                                template: calendarTemplate
                            )
                            .contentShape(Rectangle())
                            .onTapGesture {
                                if let dict = events[index] as? [String: Any],
                                   let eventId = dict["id"] as? String {
                                    selectedEventId = eventId
                                    showingDetail = true
                                }
                            }
                            
                            if index < events.count - 1 {
                                Divider()
                                    .padding(.leading, 60)
                            }
                        }
                    }
                }
                .refreshable {
                    await loadEvents()
                }
            }
        }
        .task {
            if authService.isAuthenticated {
                await loadEvents()
            }
        }
        .sheet(isPresented: $showingDetail) {
            if let eventId = selectedEventId {
                CalendarEventDetailSheet(eventId: eventId)
            }
        }
    }
    
    private var calendarTemplate: RowTemplate {
        RowTemplate(from: [
            "icon": AnyCodable("{{icon}}"),
            "iconColor": AnyCodable("{{iconColor}}"),
            "title": AnyCodable("{{title}}"),
            "subtitle": AnyCodable("{{timeRange}}"),
            "detail": AnyCodable("{{location}}"),
            "meta": AnyCodable("{{relativeTime}}")
        ])
    }
    
    private func loadEvents() async {
        isLoading = true
        errorMessage = nil
        
        do {
            let fetchedEvents = try await graphService.fetchCalendarEvents(accountId: panel.config.accountId)
            
            // Convert to dictionaries with computed fields
            var eventDicts: [[String: Any]] = []
            for event in fetchedEvents {
                var dict: [String: Any] = [
                    "id": event.id,
                    "title": event.subject ?? "(No subject)"
                ]
                
                // Compute icon
                let icon = (event.isAllDay ?? false) ? "calendar" : "calendar.badge.clock"
                dict["icon"] = icon
                
                // Compute icon color (blue by default, orange if soon)
                let iconColor = isEventSoon(event) ? "#FF9500" : "#007AFF"
                dict["iconColor"] = iconColor
                
                // Compute time range
                let timeRange = formatTimeRange(event)
                dict["timeRange"] = timeRange
                
                // Compute location
                let location = event.location?.displayName ?? ""
                dict["location"] = location
                
                // Compute relative time
                let relativeTime = formatRelativeTime(event)
                dict["relativeTime"] = relativeTime
                
                eventDicts.append(dict)
            }
            
            // Share events with Intelligence Engine for conflict detection
            shareEventsWithIntelligence(fetchedEvents)
            
            await MainActor.run {
                self.events = eventDicts
                self.isLoading = false
            }
        } catch {
            await MainActor.run {
                self.errorMessage = error.localizedDescription
                self.isLoading = false
            }
        }
    }
    
    private func isEventSoon(_ event: MicrosoftCalendarEvent) -> Bool {
        guard let startStr = event.start?.dateTime else { return false }
        guard let startDate = parseDateTime(startStr) else { return false }
        
        let now = Date()
        let twoHours: TimeInterval = 2 * 60 * 60
        return startDate.timeIntervalSince(now) < twoHours && startDate > now
    }
    
    private func formatTimeRange(_ event: MicrosoftCalendarEvent) -> String {
        if event.isAllDay ?? false {
            return "All day"
        }
        
        guard let startStr = event.start?.dateTime,
              let endStr = event.end?.dateTime else {
            return ""
        }
        
        guard let startDate = parseDateTime(startStr),
              let endDate = parseDateTime(endStr) else {
            return ""
        }
        
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        
        return "\(formatter.string(from: startDate)) - \(formatter.string(from: endDate))"
    }
    
    private func formatRelativeTime(_ event: MicrosoftCalendarEvent) -> String {
        guard let startStr = event.start?.dateTime else { return "" }
        guard let startDate = parseDateTime(startStr) else { return "" }
        
        let now = Date()
        let calendar = Calendar.current
        
        if calendar.isDateInToday(startDate) {
            return "Today"
        } else if calendar.isDateInTomorrow(startDate) {
            return "Tomorrow"
        } else if startDate < now {
            return "Past"
        } else {
            let components = calendar.dateComponents([.day], from: now, to: startDate)
            if let days = components.day, days <= 7 {
                let formatter = DateFormatter()
                formatter.dateFormat = "EEEE"
                return formatter.string(from: startDate)
            } else {
                let formatter = DateFormatter()
                formatter.dateStyle = .short
                return formatter.string(from: startDate)
            }
        }
    }
    
    private func parseDateTime(_ dateTimeStr: String) -> Date? {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = formatter.date(from: dateTimeStr) {
            return date
        }
        
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: dateTimeStr)
    }
    
    // MARK: - Intelligence Integration
    
    private func shareEventsWithIntelligence(_ events: [MicrosoftCalendarEvent]) {
        // Convert Microsoft events to bridge format for Intelligence Engine
        let bridgeEvents = events.compactMap { event -> CalendarEventBridge? in
            guard let startStr = event.start?.dateTime,
                  let startDate = parseDateTime(startStr) else {
                return nil
            }
            
            return CalendarEventBridge(
                id: event.id,
                title: event.subject ?? "(No subject)",
                calendarName: "Microsoft Calendar",
                startDate: startDate
            )
        }
        
        let bridgeData = CalendarBridgeData(
            eventCount: bridgeEvents.count,
            events: bridgeEvents,
            timestamp: Date().timeIntervalSince1970
        )
        
        // Write to dataStore for Intelligence Engine
        Task {
            do {
                try await TellmiPlatform.shared.dataStore.write(
                    namespace: "calendar.events",
                    data: bridgeData,
                    appletId: panel.manifest.id
                )
                print("📅 Shared \(bridgeEvents.count) events with Intelligence Engine")
            } catch {
                print("⚠️ Failed to write calendar events: \(error)")
            }
        }
    }
}

// MARK: - Event Detail Sheet

struct CalendarEventDetailSheet: View {
    let eventId: String
    @Environment(\.dismiss) private var dismiss
    
    @State private var event: MicrosoftCalendarEvent?
    @State private var isLoading = true
    @State private var errorMessage: String?
    
    private let graphService = MicrosoftGraphService.shared
    
    var body: some View {
        NavigationView {
            ScrollView {
                if isLoading {
                    ProgressView()
                        .padding()
                } else if let error = errorMessage {
                    VStack(spacing: 16) {
                        Image(systemName: "exclamationmark.triangle")
                            .font(.system(size: 48))
                            .foregroundColor(.orange)
                        Text("Error Loading Event")
                            .font(.headline)
                        Text(error)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding()
                } else if let event = event {
                    VStack(alignment: .leading, spacing: 24) {
                        // Subject
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Subject")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            Text(event.subject ?? "(No subject)")
                                .font(.title3)
                                .bold()
                        }
                        
                        Divider()
                        
                        // Time
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Time")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            
                            if event.isAllDay ?? false {
                                Text("All day")
                                    .font(.body)
                            } else {
                                if let startStr = event.start?.dateTime,
                                   let endStr = event.end?.dateTime,
                                   let startDate = parseDateTime(startStr),
                                   let endDate = parseDateTime(endStr) {
                                    
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(formatDate(startDate))
                                            .font(.body)
                                        Text("\(formatTime(startDate)) - \(formatTime(endDate))")
                                            .font(.body)
                                            .foregroundColor(.secondary)
                                    }
                                }
                            }
                        }
                        
                        // Location
                        if let location = event.location?.displayName, !location.isEmpty {
                            Divider()
                            
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Location")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                Text(location)
                                    .font(.body)
                            }
                        }
                        
                        // Description
                        if let description = event.bodyPreview, !description.isEmpty {
                            Divider()
                            
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Description")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                Text(description)
                                    .font(.body)
                            }
                        }
                        
                        // Open in Outlook
                        if let webLink = event.webLink, let url = URL(string: webLink) {
                            Divider()
                            
                            Link(destination: url) {
                                HStack {
                                    Image(systemName: "arrow.up.forward.square")
                                    Text("Open in Outlook")
                                }
                                .font(.body)
                                .foregroundColor(.blue)
                            }
                        }
                    }
                    .padding()
                }
            }
            .navigationTitle("Event Details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") {
                        dismiss()
                    }
                }
            }
            .task {
                await loadEvent()
            }
        }
    }
    
    private func loadEvent() async {
        isLoading = true
        errorMessage = nil
        
        do {
            // Note: MicrosoftGraphService doesn't have fetchCalendarEvent(id:) yet
            // For now, just show a placeholder or add the API method
            // Temporary: fetch all events and find by ID
            let events = try await graphService.fetchCalendarEvents(accountId: nil)
            
            await MainActor.run {
                self.event = events.first { $0.id == eventId }
                self.isLoading = false
                
                if self.event == nil {
                    self.errorMessage = "Event not found"
                }
            }
        } catch {
            await MainActor.run {
                self.errorMessage = error.localizedDescription
                self.isLoading = false
            }
        }
    }
    
    private func parseDateTime(_ dateTimeStr: String) -> Date? {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = formatter.date(from: dateTimeStr) {
            return date
        }
        
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: dateTimeStr)
    }
    
    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter.string(from: date)
    }
    
    private func formatTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}
