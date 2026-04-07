//
//  ScheduledContentManager.swift
//  Tellmi
//
//  Phase 1: core task orchestration and in-app execution checks.
//

import Foundation
import UserNotifications

@MainActor
final class ScheduledContentManager {
    static let shared = ScheduledContentManager()

    private var tasks: [ScheduledContentTask] = []
    private let defaults = UserDefaults.standard
    private let safeModeKey = "tellmi_scheduled_notification_safe_mode"

    var notificationSafeModeEnabled: Bool {
        defaults.bool(forKey: safeModeKey)
    }

    private init() {}

    func setNotificationSafeMode(_ enabled: Bool) {
        defaults.set(enabled, forKey: safeModeKey)
    }

    func runDueTasksNow(reference: Date = Date()) async {
        let dueTasks = tasks.filter { $0.isActive && isDue($0, at: reference) }
        guard !dueTasks.isEmpty else { return }
        await runTasks(dueTasks, reference: reference)
    }

    func runAllActiveTasksNow(reference: Date = Date()) async {
        print("🔄 runAllActiveTasksNow() - Total tasks: \(tasks.count)")
        let activeTasks = tasks.filter { $0.isActive }
        print("🔄 Active tasks: \(activeTasks.count)")
        guard !activeTasks.isEmpty else {
            print("🔄 No active tasks to run!")
            return
        }
        await runTasks(activeTasks, reference: reference)
    }

    private func runTasks(_ runTasks: [ScheduledContentTask], reference: Date) async {
        let maxImmediateNotifications = 2
        var suppressedNotificationCount = 0

        for (index, task) in runTasks.enumerated() {
            let body = await ScheduledContentGenerator.shared.generate(task: task, now: reference)
            let decision = task.actionSuggestionEnabled
                ? await ActionSuggestionEngine.shared.decideActions(for: task, generatedBody: body)
                : SuggestedActionDecision(suggestionsToPresent: [], autoExecutedActions: [])

            var deliveryBody = body
            if !decision.autoExecutedActions.isEmpty {
                let names = decision.autoExecutedActions.map(\.title).joined(separator: ", ")
                deliveryBody += "\n\nAuto-completed: \(names)"
            }

            var channels = task.deliveryChannels
            if notificationSafeModeEnabled {
                channels.removeAll { $0 == .notification }
            } else if index >= maxImmediateNotifications {
                let hadNotification = channels.contains(.notification)
                channels.removeAll { $0 == .notification }
                if hadNotification {
                    suppressedNotificationCount += 1
                }
            }

            let deliveryResult = await ContentDeliveryCoordinator.shared.deliver(
                task: task,
                content: deliveryBody,
                channels: channels,
                suggestedActions: decision.suggestionsToPresent
            )

            AppConfigEngine.shared.markScheduledTaskExecuted(taskId: task.id, at: reference)
            AppConfigEngine.shared.trackSuggestedActionsPresented(decision.suggestionsToPresent, contentType: task.contentType)
            AppConfigEngine.shared.appendGeneratedContent(
                GeneratedContentItem(
                    taskId: task.id,
                    contentType: task.contentType,
                    body: deliveryBody,
                    generatedAt: reference,
                    deliveredChannels: deliveryResult.successfulChannels,
                    suggestedActions: decision.suggestionsToPresent
                )
            )
        }

        if suppressedNotificationCount > 0 {
            await ContentDeliveryCoordinator.shared.deliverSystemNotice(
                title: "Tellmi Batch Update",
                body: "\(suppressedNotificationCount) additional scheduled items were processed quietly to reduce notification noise."
            )
        }

        // Keep local cache aligned with persisted state.
        self.tasks = AppConfigEngine.shared.scheduledTasks()
    }

    func reloadFromConfig(_ tasks: [ScheduledContentTask]) {
        self.tasks = tasks
        scheduleNotificationsForActiveTasks()
    }

    func createTask(from userMessage: String) throws -> ScheduledContentTask {
        let parsed = try ScheduleParser.parse(userMessage)

        return ScheduledContentTask(
            userPrompt: userMessage,
            contentType: parsed.contentType,
            schedule: parsed.schedule,
            deliveryChannels: [.notification],
            actionSuggestionEnabled: true
        )
    }

    func scheduleNotificationsForActiveTasks() {
        Task {
            let center = UNUserNotificationCenter.current()

            // Remove only Tellmi scheduled identifiers to keep behavior deterministic.
            let existing = await pendingNotificationRequests()
            let scheduledIds = existing
                .map(\.identifier)
                .filter { $0.hasPrefix("tellmi.scheduled.") }
            center.removePendingNotificationRequests(withIdentifiers: scheduledIds)

            if notificationSafeModeEnabled {
                return
            }

            for task in tasks where task.isActive {
                await scheduleNotification(for: task)
            }
        }
    }

    private func scheduleNotification(for task: ScheduledContentTask) async {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()

        guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else {
            return
        }

        let content = UNMutableNotificationContent()
        content.title = notificationTitle(for: task.contentType)
        content.body = notificationBody(for: task)
        content.sound = .default
        content.userInfo = [
            "taskId": task.id.uuidString,
            "contentType": task.contentType.rawValue,
            "prompt": task.userPrompt
        ]

        let trigger: UNCalendarNotificationTrigger
        var dateComponents = DateComponents()
        dateComponents.hour = task.schedule.time.hour
        dateComponents.minute = task.schedule.time.minute

        switch task.schedule.frequency {
        case .daily:
            trigger = UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: true)
        case .weekly:
            // If multiple days are added later, phase 2 can fan out requests.
            dateComponents.weekday = task.schedule.daysOfWeek?.first ?? 1
            trigger = UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: true)
        }

        let request = UNNotificationRequest(
            identifier: "tellmi.scheduled.\(task.id.uuidString)",
            content: content,
            trigger: trigger
        )

        do {
            try await addNotificationRequest(request)
        } catch {
            print("Failed to schedule notification for task \(task.id): \(error)")
        }
    }

    private func pendingNotificationRequests() async -> [UNNotificationRequest] {
        await withCheckedContinuation { continuation in
            UNUserNotificationCenter.current().getPendingNotificationRequests { requests in
                continuation.resume(returning: requests)
            }
        }
    }

    private func addNotificationRequest(_ request: UNNotificationRequest) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            UNUserNotificationCenter.current().add(request) { error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(returning: ())
                }
            }
        }
    }

    private func notificationTitle(for contentType: ScheduledContentType) -> String {
        switch contentType {
        case .quote:
            return "Your Daily Quote"
        case .mealPlan:
            return "Meal Plan Ready"
        case .summary:
            return "Your Daily Summary"
        case .weatherBrief:
            return "Weather Brief"
        case .custom:
            return "Scheduled Tellmi Update"
        }
    }

    private func notificationBody(for task: ScheduledContentTask) -> String {
        // Clear call-to-action for user
        "Tap to generate: \(task.userPrompt)"
    }

    private func isDue(_ task: ScheduledContentTask, at date: Date) -> Bool {
        guard task.isActive else { return false }

        let calendar = Calendar.current
        let nowHour = calendar.component(.hour, from: date)
        let nowMinute = calendar.component(.minute, from: date)

        guard nowHour == task.schedule.time.hour && nowMinute == task.schedule.time.minute else {
            return false
        }

        if let last = task.lastExecutedAt, calendar.isDate(last, equalTo: date, toGranularity: .day) {
            return false
        }

        switch task.schedule.frequency {
        case .daily:
            return true
        case .weekly:
            let weekday = calendar.component(.weekday, from: date)
            guard let days = task.schedule.daysOfWeek, !days.isEmpty else { return weekday == 1 }
            return days.contains(weekday)
        }
    }
}
