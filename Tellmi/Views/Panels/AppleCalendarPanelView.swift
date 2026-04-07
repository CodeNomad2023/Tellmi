//
//  AppleCalendarPanelView.swift
//  Tellmi
//
//  Apple Calendar panel using EventKit - config-driven architecture
//

import SwiftUI
import EventKit

struct AppleCalendarPanelView: View {
    let panel: AppletPanel
    
    @ObservedObject private var registry = PanelRegistry.shared
    @State private var events: [Any] = []
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var selectedEventId: String?
    @State private var showingDetail = false
    @State private var authStatus: EKAuthorizationStatus = .notDetermined
    
    private let eventStore = EKEventStore()
    
    private var currentPanel: AppletPanel {
        registry.panels[panel.id] ?? panel
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Text(currentPanel.config.title)
                    .font(.system(size: 20, weight: .bold))
                
                Spacer()
                
                if isLoading {
                    ProgressView()
                        .scaleEffect(0.8)
                }
            }
            .padding(.horizontal)
            
            Divider()
            
            // Permission check
            if authStatus == .notDetermined || authStatus == .denied {
                VStack(spacing: 16) {
                    Image(systemName: "calendar.badge.exclamationmark")
                        .font(.system(size: 48))
                        .foregroundColor(.red)
                    
                    Text(authStatus == .denied ? "Calendar Access Denied" : "Calendar Access Required")
                        .font(.headline)
                    
                    Text(authStatus == .denied ? 
                         "Enable Calendar access in Settings → Tellmi → Calendars" :
                         "Tellmi needs access to your calendars to show events")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                    
                    if authStatus == .notDetermined {
                        Button("Grant Access") {
                            Task { await requestAccess() }
                        }
                        .buttonStyle(.borderedProminent)
                    } else {
                        Button("Open Settings") {
                            if let url = URL(string: UIApplication.openSettingsURLString) {
                                UIApplication.shared.open(url)
                            }
                        }
                        .buttonStyle(.bordered)
                    }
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
            checkAuthStatus()
            if authStatus == .authorized {
                await loadEvents()
            }
        }
        .sheet(isPresented: $showingDetail) {
            if let eventId = selectedEventId {
                AppleCalendarEventDetailSheet(eventId: eventId, eventStore: eventStore)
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
    
    private func checkAuthStatus() {
        authStatus = EKEventStore.authorizationStatus(for: .event)
    }
    
    private func requestAccess() async {
        do {
            if #available(iOS 17.0, *) {
                try await eventStore.requestFullAccessToEvents()
                await MainActor.run {
                    authStatus = .authorized
                    Task { await loadEvents() }
                }
            } else {
                let granted = try await eventStore.requestAccess(to: .event)
                await MainActor.run {
                    authStatus = granted ? .authorized : .denied
                    if granted {
                        Task { await loadEvents() }
                    }
                }
            }
        } catch {
            await MainActor.run {
                errorMessage = error.localizedDescription
            }
        }
    }
    
    private func loadEvents() async {
        isLoading = true
        errorMessage = nil
        
        do {
            let startDate = Date()
            let endDate = Calendar.current.date(byAdding: .day, value: 7, to: startDate) ?? startDate
            
            let predicate = eventStore.predicateForEvents(withStart: startDate, end: endDate, calendars: nil)
            let ekEvents = eventStore.events(matching: predicate)
            
            // Convert to dictionaries with computed fields
            var eventDicts: [[String: Any]] = []
            for event in ekEvents {
                var dict: [String: Any] = [
                    "id": event.eventIdentifier,
                    "title": event.title ?? "(No title)"
                ]
                
                // Compute icon
                let icon = event.isAllDay ? "calendar" : "calendar.badge.clock"
                dict["icon"] = icon
                
                // Compute icon color (use calendar color)
                let uiColor = UIColor(cgColor: event.calendar.cgColor)
                var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
                uiColor.getRed(&r, green: &g, blue: &b, alpha: &a)
                let hexColor = String(format: "#%02X%02X%02X", Int(r * 255), Int(g * 255), Int(b * 255))
                dict["iconColor"] = hexColor
                
                // Compute time range
                let timeRange = formatTimeRange(event)
                dict["timeRange"] = timeRange
                
                // Compute location
                let location = event.location ?? ""
                dict["location"] = location
                
                // Compute relative time
                let relativeTime = formatRelativeTime(event.startDate)
                dict["relativeTime"] = relativeTime
                
                eventDicts.append(dict)
            }
            
            // Share events with Intelligence Engine for conflict detection
            shareEventsWithIntelligence(ekEvents)
            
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
    
    private func formatTimeRange(_ event: EKEvent) -> String {
        if event.isAllDay {
            return "All day"
        }
        
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        
        return "\(formatter.string(from: event.startDate)) - \(formatter.string(from: event.endDate))"
    }
    
    private func formatRelativeTime(_ date: Date) -> String {
        let calendar = Calendar.current
        let now = Date()
        
        if calendar.isDateInToday(date) {
            return "Today"
        } else if calendar.isDateInTomorrow(date) {
            return "Tomorrow"
        } else if date < now {
            return "Past"
        } else {
            let components = calendar.dateComponents([.day], from: now, to: date)
            if let days = components.day, days <= 7 {
                let formatter = DateFormatter()
                formatter.dateFormat = "EEEE"
                return formatter.string(from: date)
            } else {
                let formatter = DateFormatter()
                formatter.dateStyle = .short
                return formatter.string(from: date)
            }
        }
    }
    
    // MARK: - Intelligence Integration
    
    private func shareEventsWithIntelligence(_ events: [EKEvent]) {
        // Convert EKEvents to bridge format for Intelligence Engine
        let bridgeEvents = events.map { event in
            CalendarEventBridge(
                id: event.eventIdentifier,
                title: event.title ?? "(No title)",
                calendarName: event.calendar.title,
                startDate: event.startDate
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
                print("📅 Shared \(bridgeEvents.count) Apple events with Intelligence Engine")
            } catch {
                print("⚠️ Failed to write Apple calendar events: \(error)")
            }
        }
    }
}

// MARK: - Event Detail Sheet

struct AppleCalendarEventDetailSheet: View {
    let eventId: String
    let eventStore: EKEventStore
    @Environment(\.dismiss) private var dismiss
    
    @State private var event: EKEvent?
    
    var body: some View {
        NavigationView {
            ScrollView {
                if let event = event {
                    VStack(alignment: .leading, spacing: 24) {
                        // Title
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Title")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            Text(event.title ?? "(No title)")
                                .font(.title3)
                                .bold()
                        }
                        
                        Divider()
                        
                        // Time
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Time")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            
                            if event.isAllDay {
                                Text("All day")
                                    .font(.body)
                            } else {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(formatDate(event.startDate))
                                        .font(.body)
                                    Text("\(formatTime(event.startDate)) - \(formatTime(event.endDate))")
                                        .font(.body)
                                        .foregroundColor(.secondary)
                                }
                            }
                        }
                        
                        // Calendar
                        Divider()
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Calendar")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            HStack {
                                Circle()
                                    .fill(Color(cgColor: event.calendar.cgColor))
                                    .frame(width: 12, height: 12)
                                Text(event.calendar.title)
                                    .font(.body)
                            }
                        }
                        
                        // Location
                        if let location = event.location, !location.isEmpty {
                            Divider()
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Location")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                Text(location)
                                    .font(.body)
                            }
                        }
                        
                        // Notes
                        if let notes = event.notes, !notes.isEmpty {
                            Divider()
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Notes")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                Text(notes)
                                    .font(.body)
                            }
                        }
                    }
                    .padding()
                } else {
                    ProgressView()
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
                loadEvent()
            }
        }
    }
    
    private func loadEvent() {
        event = eventStore.event(withIdentifier: eventId)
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
