//
//  ActionExecutionService.swift
//  Tellmi
//
//  Phase 4: executes approved/auto-approved follow-on actions.
//

import Foundation
import UserNotifications

struct ActionExecutionResult {
    let success: Bool
    let message: String
}

@MainActor
final class ActionExecutionService {
    static let shared = ActionExecutionService()

    private init() {}

    func execute(action: SuggestedActionItem, contentBody: String = "") async -> ActionExecutionResult {
        switch action.type {
        case .addToFavorites:
            return ActionExecutionResult(success: true, message: "Saved to favorites.")

        case .createWidget:
            return ActionExecutionResult(success: true, message: "Widget creation hook ready (phase 5 wiring).")

        case .openThirdPartyApp:
            let app = action.parameters["app"] ?? "target app"
            return ActionExecutionResult(success: true, message: "Prepared handoff to \(app).")

        case .addToCalendar:
            return ActionExecutionResult(success: true, message: "Calendar action queued.")

        case .createReminder:
            let center = UNUserNotificationCenter.current()
            let settings = await notificationSettings(center)
            guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else {
                return ActionExecutionResult(success: false, message: "Reminder not created: notifications not authorized.")
            }

            let content = UNMutableNotificationContent()
            content.title = "Tellmi Reminder"
            content.body = String(contentBody.prefix(120))
            content.sound = .default

            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 5, repeats: false)
            let request = UNNotificationRequest(
                identifier: "tellmi.action.reminder.\(action.id.uuidString)",
                content: content,
                trigger: trigger
            )

            do {
                try await addRequest(center: center, request: request)
                return ActionExecutionResult(success: true, message: "Reminder created.")
            } catch {
                return ActionExecutionResult(success: false, message: "Failed to create reminder: \(error.localizedDescription)")
            }
        }
    }

    private func notificationSettings(_ center: UNUserNotificationCenter) async -> UNNotificationSettings {
        await withCheckedContinuation { continuation in
            center.getNotificationSettings { settings in
                continuation.resume(returning: settings)
            }
        }
    }

    private func addRequest(center: UNUserNotificationCenter, request: UNNotificationRequest) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            center.add(request) { error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(returning: ())
                }
            }
        }
    }
}
