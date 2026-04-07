//
//  TasksPanelView.swift
//  Tellmi
//
//  Microsoft To Do panel - config-driven architecture
//  Follows OneDrive/Email pattern: DataListRow + template
//

import SwiftUI

struct TasksPanelView: View {
    let panel: AppletPanel
    
    @ObservedObject private var authService = MicrosoftAuthService.shared
    @State private var lists: [MicrosoftToDoList] = []
    @State private var selectedListId: String?
    @State private var tasks: [Any] = []
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var showingListPicker = false
    
    private let graphService = MicrosoftGraphService.shared
    
    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Text(panel.config.title)
                    .font(.system(size: 20, weight: .bold))
                
                Spacer()
                
                if !lists.isEmpty {
                    Button(action: { showingListPicker = true }) {
                        HStack(spacing: 4) {
                            Text(selectedList?.displayName ?? "Select List")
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
            
            // Auth check
            if !authService.isAuthenticated {
                VStack(spacing: 16) {
                    Image(systemName: "checkmark.circle.badge.xmark")
                        .font(.system(size: 48))
                        .foregroundColor(.gray)
                    Text("Connect Microsoft Account")
                        .font(.headline)
                    Text("Sign in to view your tasks")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                    
                    Button("Connect Account") {
                        Task {
                            try? await authService.signIn()
                            await loadLists()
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
                    Text("Error Loading Tasks")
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
                                await loadTasks()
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
                    Text("No Task Lists")
                        .font(.headline)
                    Text("Create a task list in Microsoft To Do")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(40)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if selectedListId == nil {
                VStack(spacing: 16) {
                    Image(systemName: "list.bullet")
                        .font(.system(size: 48))
                        .foregroundColor(.blue)
                    Text("Select a Task List")
                        .font(.headline)
                    
                    Button("Choose List") {
                        showingListPicker = true
                    }
                    .buttonStyle(.borderedProminent)
                }
                .padding(40)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if tasks.isEmpty && !isLoading {
                VStack(spacing: 16) {
                    Image(systemName: "checkmark.circle")
                        .font(.system(size: 48))
                        .foregroundColor(.green)
                    Text("No Tasks")
                        .font(.headline)
                    Text("All tasks completed!")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .padding(40)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(tasks.indices, id: \.self) { index in
                            DataListRow(
                                item: tasks[index],
                                template: tasksTemplate
                            )
                            .contentShape(Rectangle())
                            .onTapGesture {
                                Task {
                                    await toggleTaskComplete(at: index)
                                }
                            }
                            
                            if index < tasks.count - 1 {
                                Divider()
                                    .padding(.leading, 60)
                            }
                        }
                    }
                }
                .refreshable {
                    await loadTasks()
                }
            }
        }
        .task {
            if authService.isAuthenticated {
                await loadLists()
            }
        }
        .sheet(isPresented: $showingListPicker) {
            NavigationView {
                List(lists) { list in
                    Button(action: {
                        selectedListId = list.id
                        showingListPicker = false
                        Task { await loadTasks() }
                    }) {
                        HStack {
                            Text(list.displayName ?? "Untitled List")
                            Spacer()
                            if list.id == selectedListId {
                                Image(systemName: "checkmark")
                                    .foregroundColor(.blue)
                            }
                        }
                    }
                }
                .navigationTitle("Task Lists")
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
    
    private var selectedList: MicrosoftToDoList? {
        lists.first { $0.id == selectedListId }
    }
    
    private var tasksTemplate: RowTemplate {
        RowTemplate(from: [
            "icon": AnyCodable("{{icon}}"),
            "iconColor": AnyCodable("{{iconColor}}"),
            "title": AnyCodable("{{title}}"),
            "subtitle": AnyCodable("{{notes}}"),
            "detail": AnyCodable(""),
            "meta": AnyCodable("{{dueDate}}")
        ])
    }
    
    private func loadLists() async {
        isLoading = true
        errorMessage = nil
        
        do {
            let fetchedLists = try await graphService.fetchToDoLists(accountId: nil)
            
            await MainActor.run {
                self.lists = fetchedLists
                self.isLoading = false
                
                // Auto-select first list
                if selectedListId == nil, let first = fetchedLists.first {
                    self.selectedListId = first.id
                    Task { await loadTasks() }
                }
            }
        } catch {
            await MainActor.run {
                self.errorMessage = error.localizedDescription
                self.isLoading = false
            }
        }
    }
    
    private func loadTasks() async {
        guard let listId = selectedListId else { return }
        
        isLoading = true
        errorMessage = nil
        
        do {
            let fetchedTasks = try await graphService.fetchToDoTasks(listId: listId, accountId: nil)
            
            // Convert to dictionaries with computed fields
            var taskDicts: [[String: Any]] = []
            for task in fetchedTasks {
                var dict: [String: Any] = [
                    "id": task.id,
                    "listId": listId,
                    "title": task.title ?? "(No title)"
                ]
                
                // Compute icon
                let isCompleted = (task.status ?? "") == "completed"
                let icon = isCompleted ? "checkmark.circle.fill" : "circle"
                dict["icon"] = icon
                
                // Compute icon color
                let iconColor = isCompleted ? "#34C759" : "#8E8E93"
                dict["iconColor"] = iconColor
                
                // Compute notes (first line of body)
                let notes = task.body?.content?.components(separatedBy: "\n").first ?? ""
                dict["notes"] = notes
                
                // Compute due date
                let dueDate = formatDueDate(task)
                dict["dueDate"] = dueDate
                
                // Store original status for toggle
                dict["status"] = task.status ?? "notStarted"
                
                taskDicts.append(dict)
            }
            
            await MainActor.run {
                self.tasks = taskDicts
                self.isLoading = false
            }
        } catch {
            await MainActor.run {
                self.errorMessage = error.localizedDescription
                self.isLoading = false
            }
        }
    }
    
    private func toggleTaskComplete(at index: Int) async {
        guard let dict = tasks[index] as? [String: Any],
              let taskId = dict["id"] as? String,
              let listId = dict["listId"] as? String,
              let currentStatus = dict["status"] as? String else {
            return
        }
        
        let newStatus = (currentStatus == "completed") ? "notStarted" : "completed"
        
        do {
            try await graphService.updateToDoTaskStatus(listId: listId, taskId: taskId, status: newStatus, accountId: nil)
            
            // Reload tasks to reflect change
            await loadTasks()
        } catch {
            await MainActor.run {
                self.errorMessage = "Failed to update task: \(error.localizedDescription)"
            }
        }
    }
    
    private func formatDueDate(_ task: MicrosoftToDoTask) -> String {
        guard let dueDateStr = task.dueDateTime?.dateTime else { return "" }
        guard let dueDate = parseDateTime(dueDateStr) else { return "" }
        
        let now = Date()
        let calendar = Calendar.current
        
        if calendar.isDateInToday(dueDate) {
            return "Today"
        } else if calendar.isDateInTomorrow(dueDate) {
            return "Tomorrow"
        } else if dueDate < now {
            return "Overdue"
        } else {
            let components = calendar.dateComponents([.day], from: now, to: dueDate)
            if let days = components.day, days <= 7 {
                let formatter = DateFormatter()
                formatter.dateFormat = "EEEE"
                return formatter.string(from: dueDate)
            } else {
                let formatter = DateFormatter()
                formatter.dateStyle = .short
                return formatter.string(from: dueDate)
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
}
