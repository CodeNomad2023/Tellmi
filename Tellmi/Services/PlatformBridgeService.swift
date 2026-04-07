//
//  PlatformBridgeService.swift
//  Tellmi
//
//  Bridges existing views to platform infrastructure.
//  Writes data from legacy views into platform dataStore.
//

import Foundation

@MainActor
class PlatformBridgeService {
    static let shared = PlatformBridgeService()
    
    private init() {
        print("🌉 PlatformBridgeService initialized")
    }
    
    // MARK: - Email Bridge
    
    func syncEmailData(messages: [MicrosoftMessage], folderId: String) async {
        let appletId = "com.tellmi.email.workspace"
        let namespace = determineEmailNamespace(folderId: folderId)
        
        await writeToDataStore(
            appletId: appletId,
            namespace: namespace,
            data: EmailBridgeData(
                folderId: folderId,
                messageCount: messages.count,
                messages: messages.prefix(10).map { EmailMessageBridge(
                    id: $0.id,
                    subject: $0.subject ?? "",
                    from: $0.from?.emailAddress.address ?? "",
                    isRead: $0.isRead ?? true
                )},
                timestamp: Date().timeIntervalSince1970
            )
        )
    }
    
    private func determineEmailNamespace(folderId: String) -> String {
        let lower = folderId.lowercased()
        if lower.contains("inbox") { return "email.inbox" }
        if lower.contains("sent") { return "email.sent" }
        if lower.contains("draft") { return "email.drafts" }
        return "email.inbox"
    }
    
    // MARK: - Calendar Bridge
    
    func syncCalendarEvents(_ events: [DataPoint]) async {
        let appletId = "com.tellmi.calendar.workspace"
        let namespace = "calendar.events"
        
        let calendarEvents = events.compactMap { point -> CalendarEventBridge? in
            if case .event(let event) = point.value {
                return CalendarEventBridge(
                    id: event.id,
                    title: event.title,
                    calendarName: event.calendarName,
                    startDate: event.startDate
                )
            }
            return nil
        }
        
        await writeToDataStore(
            appletId: appletId,
            namespace: namespace,
            data: CalendarBridgeData(
                eventCount: calendarEvents.count,
                events: Array(calendarEvents.prefix(20)),
                timestamp: Date().timeIntervalSince1970
            )
        )
    }
    
    // MARK: - Tasks Bridge
    
    func syncTasks(_ reminders: [DataPoint]) async {
        let appletId = "com.tellmi.tasks.workspace"
        let namespace = "tasks.list"
        
        let tasks = reminders.compactMap { point -> TaskBridge? in
            if case .task(let task) = point.value {
                return TaskBridge(
                    id: task.id,
                    title: task.title,
                    isCompleted: task.isCompleted,
                    dueDate: task.dueDate
                )
            }
            return nil
        }
        
        await writeToDataStore(
            appletId: appletId,
            namespace: namespace,
            data: TaskBridgeData(
                taskCount: tasks.count,
                tasks: Array(tasks.prefix(30)),
                timestamp: Date().timeIntervalSince1970
            )
        )
    }
    
    // MARK: - Generic Write
    
    private func writeToDataStore<T: Codable>(appletId: String, namespace: String, data: T) async {
        // Request permission (auto-granted for built-in applets)
        _ = try? await TellmiPlatform.shared.permissionManager.requestPermission(
            appletId: appletId,
            namespace: namespace
        )
        
        // Write to dataStore
        do {
            try await TellmiPlatform.shared.dataStore.write(
                namespace: namespace,
                data: data,
                appletId: appletId
            )
            print("🌉 Synced data to platform: \(namespace)")
        } catch {
            print("🌉 ❌ Failed to sync: \(error.localizedDescription)")
        }
    }
}

// MARK: - Bridge Data Models

struct EmailBridgeData: Codable {
    let folderId: String
    let messageCount: Int
    let messages: [EmailMessageBridge]
    let timestamp: TimeInterval
}

struct EmailMessageBridge: Codable {
    let id: String
    let subject: String
    let from: String
    let isRead: Bool
}

struct CalendarBridgeData: Codable {
    let eventCount: Int
    let events: [CalendarEventBridge]
    let timestamp: TimeInterval
}

struct CalendarEventBridge: Codable {
    let id: String
    let title: String
    let calendarName: String
    let startDate: Date
}

struct TaskBridgeData: Codable {
    let taskCount: Int
    let tasks: [TaskBridge]
    let timestamp: TimeInterval
}

struct TaskBridge: Codable {
    let id: String
    let title: String
    let isCompleted: Bool
    let dueDate: Date?
}
