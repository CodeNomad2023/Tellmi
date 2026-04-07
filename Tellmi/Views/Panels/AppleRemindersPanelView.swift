//
//  AppleRemindersPanelView.swift
//  Tellmi
//
//  Apple Reminders panel using EventKit - config-driven architecture
//

import SwiftUI
import EventKit

struct AppleRemindersPanelView: View {
    let panel: AppletPanel
    
    @ObservedObject private var registry = PanelRegistry.shared
    @State private var lists: [EKCalendar] = []
    @State private var selectedListId: String?
    @State private var reminders: [Any] = []
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var showingListPicker = false
    @State private var authStatus: EKAuthorizationStatus = .notDetermined
    
    private let eventStore = EKEventStore()
    
    private var currentPanel: AppletPanel {
        registry.panels[panel.id] ?? panel
    }
    
    private var selectedList: EKCalendar? {
        lists.first { $0.calendarIdentifier == selectedListId }
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Text(currentPanel.config.title)
                    .font(.system(size: 20, weight: .bold))
                
                Spacer()
                
                if !lists.isEmpty {
                    Button(action: { showingListPicker = true }) {
                        HStack(spacing: 4) {
                            Text(selectedList?.title ?? "Select List")
                                .font(.subheadline)
                            Image(systemName: "chevron.down")
                                .font(.caption)
                        }
                        .foregroundColor(.blue)
                    }
                }
                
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
                    Image(systemName: "checklist.unchecked")
                        .font(.system(size: 48))
                        .foregroundColor(.orange)
                    
                    Text(authStatus == .denied ? "Reminders Access Denied" : "Reminders Access Required")
                        .font(.headline)
                    
                    Text(authStatus == .denied ?
                         "Enable Reminders access in Settings → Tellmi → Reminders" :
                         "Tellmi needs access to your reminders to show tasks")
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
                    Text("Error Loading Reminders")
                        .font(.headline)
                    Text(error)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                    
                    Button("Retry") {
                        Task {
                            if selectedListId == nil {
                                await loadLists()
                            } else {
                                await loadReminders()
                            }
                        }
                    }
                    .buttonStyle(.bordered)
                }
                .padding(40)
            } else if lists.isEmpty && !isLoading {
                VStack(spacing: 16) {
                    Image(systemName: "tray")
                        .font(.system(size: 48))
                        .foregroundColor(.gray)
                    Text("No Reminder Lists")
                        .font(.headline)
                    Text("Create a reminder list in the Reminders app")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .padding(40)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if selectedListId == nil {
                VStack(spacing: 16) {
                    Image(systemName: "list.bullet")
                        .font(.system(size: 48))
                        .foregroundColor(.blue)
                    Text("Select a Reminder List")
                        .font(.headline)
                    
                    Button("Choose List") {
                        showingListPicker = true
                    }
                    .buttonStyle(.borderedProminent)
                }
                .padding(40)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if reminders.isEmpty && !isLoading {
                VStack(spacing: 16) {
                    Image(systemName: "checkmark.circle")
                        .font(.system(size: 48))
                        .foregroundColor(.green)
                    Text("No Reminders")
                        .font(.headline)
                    Text("All reminders completed!")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .padding(40)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(reminders.indices, id: \.self) { index in
                            DataListRow(
                                item: reminders[index],
                                template: remindersTemplate
                            )
                            .contentShape(Rectangle())
                            .onTapGesture {
                                Task {
                                    await toggleReminderComplete(at: index)
                                }
                            }
                            
                            if index < reminders.count - 1 {
                                Divider()
                                    .padding(.leading, 60)
                            }
                        }
                    }
                }
                .refreshable {
                    await loadReminders()
                }
            }
        }
        .task {
            checkAuthStatus()
            if authStatus == .authorized {
                await loadLists()
            }
        }
        .sheet(isPresented: $showingListPicker) {
            NavigationView {
                List(lists, id: \.calendarIdentifier) { list in
                    Button(action: {
                        selectedListId = list.calendarIdentifier
                        showingListPicker = false
                        Task { await loadReminders() }
                    }) {
                        HStack {
                            Circle()
                                .fill(Color(cgColor: list.cgColor))
                                .frame(width: 12, height: 12)
                            Text(list.title)
                            Spacer()
                            if list.calendarIdentifier == selectedListId {
                                Image(systemName: "checkmark")
                                    .foregroundColor(.blue)
                            }
                        }
                    }
                }
                .navigationTitle("Reminder Lists")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") {
                            showingListPicker = false
                        }
                    }
                }
            }
        }
    }
    
    private var remindersTemplate: RowTemplate {
        RowTemplate(from: [
            "icon": AnyCodable("{{icon}}"),
            "iconColor": AnyCodable("{{iconColor}}"),
            "title": AnyCodable("{{title}}"),
            "subtitle": AnyCodable("{{notes}}"),
            "meta": AnyCodable("{{dueDate}}")
        ])
    }
    
    private func checkAuthStatus() {
        authStatus = EKEventStore.authorizationStatus(for: .reminder)
    }
    
    private func requestAccess() async {
        do {
            if #available(iOS 17.0, *) {
                try await eventStore.requestFullAccessToReminders()
                await MainActor.run {
                    authStatus = .authorized
                    Task { await loadLists() }
                }
            } else {
                let granted = try await eventStore.requestAccess(to: .reminder)
                await MainActor.run {
                    authStatus = granted ? .authorized : .denied
                    if granted {
                        Task { await loadLists() }
                    }
                }
            }
        } catch {
            await MainActor.run {
                errorMessage = error.localizedDescription
            }
        }
    }
    
    private func loadLists() async {
        isLoading = true
        errorMessage = nil
        
        do {
            let calendars = eventStore.calendars(for: .reminder)
            
            await MainActor.run {
                self.lists = calendars
                self.isLoading = false
                
                // Auto-select first list
                if selectedListId == nil, let first = calendars.first {
                    self.selectedListId = first.calendarIdentifier
                    Task { await loadReminders() }
                }
            }
        } catch {
            await MainActor.run {
                self.errorMessage = error.localizedDescription
                self.isLoading = false
            }
        }
    }
    
    private func loadReminders() async {
        guard let listId = selectedListId,
              let calendar = lists.first(where: { $0.calendarIdentifier == listId }) else {
            return
        }
        
        isLoading = true
        errorMessage = nil
        
        let predicate = eventStore.predicateForIncompleteReminders(withDueDateStarting: nil, ending: nil, calendars: [calendar])
        
        eventStore.fetchReminders(matching: predicate) { ekReminders in
            guard let ekReminders = ekReminders else {
                Task { @MainActor in
                    self.isLoading = false
                }
                return
            }
            
            // Convert to dictionaries with computed fields
            var reminderDicts: [[String: Any]] = []
            for reminder in ekReminders {
                var dict: [String: Any] = [
                    "id": reminder.calendarItemIdentifier,
                    "title": reminder.title ?? "(No title)"
                ]
                
                // Compute icon
                let icon = reminder.isCompleted ? "checkmark.circle.fill" : "circle"
                dict["icon"] = icon
                
                // Compute icon color
                let iconColor = reminder.isCompleted ? "#34C759" : "#8E8E93"
                dict["iconColor"] = iconColor
                
                // Compute notes
                let notes = reminder.notes ?? ""
                dict["notes"] = notes
                
                // Compute due date
                let dueDate = self.formatDueDate(reminder.dueDateComponents)
                dict["dueDate"] = dueDate
                
                reminderDicts.append(dict)
            }
            
            Task { @MainActor in
                self.reminders = reminderDicts
                self.isLoading = false
            }
        }
    }
    
    private func toggleReminderComplete(at index: Int) async {
        guard let dict = reminders[index] as? [String: Any],
              let reminderId = dict["id"] as? String else {
            return
        }
        
        guard let reminder = eventStore.calendarItem(withIdentifier: reminderId) as? EKReminder else {
            return
        }
        
        reminder.isCompleted = !reminder.isCompleted
        
        do {
            try eventStore.save(reminder, commit: true)
            await loadReminders()
        } catch {
            await MainActor.run {
                self.errorMessage = "Failed to update reminder: \(error.localizedDescription)"
            }
        }
    }
    
    private func formatDueDate(_ components: DateComponents?) -> String {
        guard let components = components,
              let date = Calendar.current.date(from: components) else {
            return ""
        }
        
        let now = Date()
        let calendar = Calendar.current
        
        if calendar.isDateInToday(date) {
            return "Today"
        } else if calendar.isDateInTomorrow(date) {
            return "Tomorrow"
        } else if date < now {
            return "Overdue"
        } else {
            let days = calendar.dateComponents([.day], from: now, to: date)
            if let dayCount = days.day, dayCount <= 7 {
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
}
