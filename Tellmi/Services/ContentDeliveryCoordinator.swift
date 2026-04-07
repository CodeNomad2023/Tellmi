//
//  ContentDeliveryCoordinator.swift
//  Tellmi
//
//  Delivers scheduled content via notifications, widgets, and overlays
//

import Foundation
import UserNotifications

@MainActor
final class ContentDeliveryCoordinator: NSObject, UNUserNotificationCenterDelegate {
    static let shared = ContentDeliveryCoordinator()
    
    private let notificationCenter = UNUserNotificationCenter.current()
    
    private override init() {
        super.init()
        notificationCenter.delegate = self
        Task {
            await requestNotificationPermission()
        }
    }
    
    // MARK: - UNUserNotificationCenterDelegate
    
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        // Show notifications even when app is in foreground
        completionHandler([.banner, .sound, .badge])
    }
    
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        // Handle notification tap - check if it's a scheduled content notification
        let identifier = response.notification.request.identifier
        
        if identifier.hasPrefix("tellmi.scheduled.") {
            // Extract task ID from identifier
            let taskIdString = identifier.replacingOccurrences(of: "tellmi.scheduled.", with: "")
            
            print("🔔 User tapped scheduled content notification: \(taskIdString)")
            
            // Execute the scheduled task now
            Task { @MainActor in
                await ScheduledContentManager.shared.runDueTasksNow()
                print("🔔 Executed scheduled tasks after notification tap")
            }
        }
        
        completionHandler()
    }
    
    private func requestNotificationPermission() async {
        do {
            let granted = try await notificationCenter.requestAuthorization(options: [.alert, .sound, .badge])
            print("📦 Notification permission: \(granted ? "✅ Granted" : "❌ Denied")")
        } catch {
            print("📦 ❌ Notification permission error: \(error)")
        }
    }
    
    func deliver(
        task: ScheduledContentTask,
        content: String,
        channels: [ScheduledDeliveryChannel],
        suggestedActions: [SuggestedActionItem]
    ) async -> DeliveryResult {
        print("📦 Delivering content:")
        print("📦   Task: \(task.id)")
        print("📦   Content: \(content)")
        print("📦   Channels: \(channels.map { String(describing: $0) })")
        
        var successfulChannels: [ScheduledDeliveryChannel] = []
        var failures: [DeliveryFailure] = []
        
        for channel in channels {
            switch channel {
            case .notification:
                do {
                    try await sendNotification(content: content, taskId: task.id)
                    successfulChannels.append(channel)
                    print("📦   ✅ Notification sent")
                } catch {
                    failures.append(DeliveryFailure(channel: channel, reason: error.localizedDescription))
                    print("📦   ❌ Notification failed: \(error)")
                }
                
            case .widget:
                // TODO: Update widget with content
                print("📦   ⏩ Widget delivery not implemented yet")
                
            case .overlay:
                // TODO: Show in-app overlay
                print("📦   ⏩ Overlay delivery not implemented yet")
            }
        }
        
        return DeliveryResult(
            taskId: task.id,
            attemptedChannels: channels,
            successfulChannels: successfulChannels,
            failures: failures,
            content: content
        )
    }
    
    private func sendNotification(content: String, taskId: UUID) async throws {
        let notification = UNMutableNotificationContent()
        notification.title = "Tellmi"
        notification.body = content
        notification.sound = .default
        notification.badge = 1
        notification.userInfo = ["taskId": taskId.uuidString]
        
        let request = UNNotificationRequest(
            identifier: UUID().uuidString,
            content: notification,
            trigger: nil  // Deliver immediately
        )
        
        try await notificationCenter.add(request)
    }
    
    func deliverSystemNotice(title: String, body: String) async {
        print("📦 [STUB] System notice: \(title) - \(body)")
    }
}

// MARK: - Models (Match original structure)

struct DeliveryResult: Codable, Hashable, Identifiable {
    let id: UUID
    let taskId: UUID
    let attemptedChannels: [ScheduledDeliveryChannel]
    let successfulChannels: [ScheduledDeliveryChannel]
    let failures: [DeliveryFailure]
    let content: String
    let timestamp: Date
    
    init(
        id: UUID = UUID(),
        taskId: UUID,
        attemptedChannels: [ScheduledDeliveryChannel],
        successfulChannels: [ScheduledDeliveryChannel],
        failures: [DeliveryFailure],
        content: String,
        timestamp: Date = Date()
    ) {
        self.id = id
        self.taskId = taskId
        self.attemptedChannels = attemptedChannels
        self.successfulChannels = successfulChannels
        self.failures = failures
        self.content = content
        self.timestamp = timestamp
    }
}

struct DeliveryFailure: Codable, Hashable {
    let channel: ScheduledDeliveryChannel
    let reason: String
}
