//
//  ActionSuggestionEngine.swift
//  Tellmi
//
//  Phase 3/4: generate follow-on actions + learning-aware filtering + auto-exec.
//

import Foundation

struct SuggestedActionDecision {
    let suggestionsToPresent: [SuggestedActionItem]
    let autoExecutedActions: [SuggestedActionItem]
}

@MainActor
final class ActionSuggestionEngine {
    static let shared = ActionSuggestionEngine()

    private let appConfigEngine = AppConfigEngine.shared

    private init() {}

    func decideActions(for task: ScheduledContentTask, generatedBody: String) async -> SuggestedActionDecision {
        let base = baseSuggestions(for: task, generatedBody: generatedBody)

        // Remove actions user consistently rejects for this content type.
        let filtered = base.filter { action in
            guard let stat = appConfigEngine.learningStat(actionType: action.type, contentType: task.contentType) else {
                return true
            }
            return !shouldStopSuggesting(action: action.type, stat: stat)
        }

        var toPresent: [SuggestedActionItem] = []
        var autoExecuted: [SuggestedActionItem] = []

        for action in filtered {
            if let stat = appConfigEngine.learningStat(actionType: action.type, contentType: task.contentType),
               shouldAutoExecute(action: action.type, stat: stat) {
                let result = await ActionExecutionService.shared.execute(action: action, contentBody: generatedBody)
                if result.success {
                    autoExecuted.append(action)
                    appConfigEngine.recordAutoExecution(actionType: action.type, contentType: task.contentType)
                } else {
                    // If auto-exec failed, still present it manually.
                    toPresent.append(action)
                }
            } else {
                toPresent.append(action)
            }
        }

        return SuggestedActionDecision(
            suggestionsToPresent: toPresent,
            autoExecutedActions: autoExecuted
        )
    }

    func handleLatestUserResponse(accepted: Bool) async -> String {
        guard let latest = appConfigEngine.latestSuggestedAction() else {
            return "No pending suggested actions right now."
        }

        return await handleUserResponse(actionId: latest.action.id, accepted: accepted)
    }

    func handleUserResponse(actionId: UUID, accepted: Bool) async -> String {
        guard let found = appConfigEngine.findSuggestedAction(actionId: actionId) else {
            return "I couldn't find that action ID. Try 'show generated content' and copy an action id=... value."
        }

        appConfigEngine.recordSuggestedActionResponse(actionId: actionId, accepted: accepted)

        guard accepted else {
            return "Got it — skipped. I logged that preference for future suggestions."
        }

        let result = await ActionExecutionService.shared.execute(action: found.action, contentBody: found.contentBody)
        return result.success ? "Done: \(result.message)" : "I tried, but hit an issue: \(result.message)"
    }

    private func shouldAutoExecute(action: SuggestedActionType, stat: ActionLearningStat) -> Bool {
        let minPresentations: Int
        let acceptanceThreshold: Double

        switch action {
        case .addToFavorites:
            minPresentations = 4
            acceptanceThreshold = 0.80
        case .createReminder:
            minPresentations = 5
            acceptanceThreshold = 0.75
        case .openThirdPartyApp:
            minPresentations = 6
            acceptanceThreshold = 0.80
        case .addToCalendar:
            minPresentations = 6
            acceptanceThreshold = 0.80
        case .createWidget:
            minPresentations = 5
            acceptanceThreshold = 0.85
        }

        return stat.presentationCount >= minPresentations && stat.acceptanceRate >= acceptanceThreshold
    }

    private func shouldStopSuggesting(action: SuggestedActionType, stat: ActionLearningStat) -> Bool {
        let minPresentations = 5
        let rejectionCutoff = 0.20 // <=20% accept = mostly rejected

        // Keep a conservative floor for high-value actions.
        switch action {
        case .openThirdPartyApp, .addToCalendar:
            return stat.presentationCount >= 7 && stat.acceptanceRate <= rejectionCutoff
        default:
            return stat.presentationCount >= minPresentations && stat.acceptanceRate <= rejectionCutoff
        }
    }

    private func baseSuggestions(for task: ScheduledContentTask, generatedBody: String) -> [SuggestedActionItem] {
        switch task.contentType {
        case .quote:
            return [
                SuggestedActionItem(type: .addToFavorites, title: "Save this quote to favorites"),
                SuggestedActionItem(type: .createWidget, title: "Add quote widget to Home")
            ]

        case .mealPlan:
            return [
                SuggestedActionItem(
                    type: .openThirdPartyApp,
                    title: "Create grocery list in Walmart",
                    parameters: ["app": "walmart", "source": "mealPlan"]
                ),
                SuggestedActionItem(type: .createReminder, title: "Set meal prep reminder")
            ]

        case .summary:
            return [
                SuggestedActionItem(type: .addToCalendar, title: "Block focus time tomorrow"),
                SuggestedActionItem(type: .createReminder, title: "Create top-priority reminder")
            ]

        case .weatherBrief:
            return [
                SuggestedActionItem(type: .createReminder, title: "Set weather-based reminder")
            ]

        case .custom:
            var suggestions: [SuggestedActionItem] = []
            let lower = generatedBody.lowercased()
            if lower.contains("meeting") || lower.contains("schedule") {
                suggestions.append(SuggestedActionItem(type: .addToCalendar, title: "Add to calendar"))
            }
            if lower.contains("buy") || lower.contains("grocery") || lower.contains("shop") {
                suggestions.append(SuggestedActionItem(type: .openThirdPartyApp, title: "Open shopping app"))
            }
            if suggestions.isEmpty {
                suggestions.append(SuggestedActionItem(type: .createReminder, title: "Create reminder from this"))
            }
            return suggestions
        }
    }
}
