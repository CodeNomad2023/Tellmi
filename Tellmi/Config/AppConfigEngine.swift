//
//  AppConfigEngine.swift
//  Tellmi
//
//  Stores app-level navigation schema (tabs + workspace panels).
//

import Foundation
import Combine

class AppConfigEngine: ObservableObject {
    static let shared = AppConfigEngine()

    @Published var appConfig: AppConfig = .tellmiDefault

    private let userDefaults = UserDefaults.standard
    private let appConfigKey = "tellmi_app_config"

    init() {
        load()
        ScheduledContentManager.shared.reloadFromConfig(appConfig.scheduledContentTasks)
    }

    func update(_ config: AppConfig) {
        appConfig = config
        save()
    }

    // MARK: - Tabs

    func setTabEnabled(tabId: UUID, enabled: Bool) {
        guard let index = appConfig.tabs.firstIndex(where: { $0.id == tabId }) else { return }
        appConfig.tabs[index].isEnabled = enabled
        appConfig.updatedAt = Date()
        save()
    }

    func renameTab(tabId: UUID, to newName: String) {
        let cleaned = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return }
        guard let index = appConfig.tabs.firstIndex(where: { $0.id == tabId }) else { return }

        let old = appConfig.tabs[index].displayName
        guard old != cleaned else { return }

        if !appConfig.tabs[index].aliases.contains(where: { $0.caseInsensitiveCompare(old) == .orderedSame }) {
            appConfig.tabs[index].aliases.append(old)
        }
        appConfig.tabs[index].displayName = cleaned
        appConfig.updatedAt = Date()
        save()
    }

    func addCustomTab(name: String, icon: String = "square.grid.2x2") {
        let cleaned = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return }

        let tab = AppTabConfig(
            displayName: cleaned,
            icon: icon,
            screen: AppScreenConfig(type: .custom, title: cleaned, metadata: ["customTabName": cleaned]),
            isEnabled: true
        )
        appConfig.tabs.append(tab)
        appConfig.updatedAt = Date()
        save()
    }

    // MARK: - Universal Workspace Panels

    func panels(for tabId: UUID) -> [WorkspacePanelConfig] {
        appConfig.workspacePanels.filter { $0.tabId == tabId && $0.isEnabled }
    }

    func addPanel(
        to tabId: UUID,
        panelType: WorkspacePanelType,
        displayName: String,
        provider: EmailProvider? = nil,
        accountIdentifier: String? = nil
    ) {
        let cleaned = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return }

        let panel = WorkspacePanelConfig(
            tabId: tabId,
            displayName: cleaned,
            panelType: panelType,
            provider: provider,
            accountIdentifier: accountIdentifier,
            isEnabled: true
        )
        
        // Trigger @Published by creating new config
        var updatedConfig = appConfig
        updatedConfig.workspacePanels.append(panel)
        updatedConfig.updatedAt = Date()
        appConfig = updatedConfig
        
        save()
    }

    func renamePanel(panelId: UUID, to newName: String) {
        let cleaned = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return }
        guard let index = appConfig.workspacePanels.firstIndex(where: { $0.id == panelId }) else { return }

        let old = appConfig.workspacePanels[index].displayName
        guard old != cleaned else { return }

        if !appConfig.workspacePanels[index].aliases.contains(where: { $0.caseInsensitiveCompare(old) == .orderedSame }) {
            appConfig.workspacePanels[index].aliases.append(old)
        }
        appConfig.workspacePanels[index].displayName = cleaned
        appConfig.updatedAt = Date()
        save()
    }

    func movePanel(in tabId: UUID, from sourceId: UUID, to destinationId: UUID) {
        guard sourceId != destinationId else { return }

        let scoped = appConfig.workspacePanels.enumerated().filter { $0.element.tabId == tabId && $0.element.isEnabled }
        guard let fromScopedIndex = scoped.firstIndex(where: { $0.element.id == sourceId }),
              let toScopedIndex = scoped.firstIndex(where: { $0.element.id == destinationId }) else { return }

        let fromGlobalIndex = scoped[fromScopedIndex].offset
        let moving = appConfig.workspacePanels.remove(at: fromGlobalIndex)

        let refreshedScoped = appConfig.workspacePanels.enumerated().filter { $0.element.tabId == tabId && $0.element.isEnabled }
        let insertGlobalIndex = refreshedScoped[toScopedIndex].offset
        appConfig.workspacePanels.insert(moving, at: insertGlobalIndex)

        appConfig.updatedAt = Date()
        save()
    }

    // MARK: - Backward-compat wrappers (existing call sites)

    func renameEmailPanel(panelId: UUID, to newName: String) {
        renamePanel(panelId: panelId, to: newName)
    }

    func moveEmailPanel(from sourceId: UUID, to destinationId: UUID) {
        let emailTabId = appConfig.tabs.first(where: { $0.screen.type == .email })?.id
        guard let emailTabId else { return }
        movePanel(in: emailTabId, from: sourceId, to: destinationId)
    }

    func addEmailPanel(displayName: String, provider: EmailProvider, accountIdentifier: String) {
        appConfig.emailPanels.append(
            EmailPanelConfig(
                displayName: displayName,
                provider: provider,
                accountIdentifier: accountIdentifier,
                isEnabled: true
            )
        )

        let defaultTabId = appConfig.tabs.first(where: { $0.screen.type == .email })?.id
            ?? appConfig.tabs.first?.id
        if let defaultTabId {
            addPanel(
                to: defaultTabId,
                panelType: .microsoftEmail,
                displayName: displayName,
                provider: provider,
                accountIdentifier: accountIdentifier
            )
        } else {
            appConfig.updatedAt = Date()
            save()
        }
    }

    // MARK: - Scheduled Content

    func scheduledTasks() -> [ScheduledContentTask] {
        appConfig.scheduledContentTasks
    }

    func latestScheduledTask(activeOnly: Bool = false) -> ScheduledContentTask? {
        let tasks = activeOnly ? appConfig.scheduledContentTasks.filter(\.isActive) : appConfig.scheduledContentTasks
        return tasks.sorted(by: { $0.createdAt > $1.createdAt }).first
    }

    enum AddScheduledTaskResult {
        case added
        case duplicate(existingTaskId: UUID)
    }

    func addScheduledTask(_ task: ScheduledContentTask) -> AddScheduledTaskResult {
        if let existing = appConfig.scheduledContentTasks.first(where: {
            $0.userPrompt.caseInsensitiveCompare(task.userPrompt) == .orderedSame
            && $0.contentType == task.contentType
            && $0.schedule == task.schedule
            && $0.isActive
        }) {
            return .duplicate(existingTaskId: existing.id)
        }

        appConfig.scheduledContentTasks.append(task)
        appConfig.updatedAt = Date()
        save()
        ScheduledContentManager.shared.reloadFromConfig(appConfig.scheduledContentTasks)
        return .added
    }

    func removeScheduledTask(taskId: UUID) {
        appConfig.scheduledContentTasks.removeAll { $0.id == taskId }
        appConfig.updatedAt = Date()
        save()
        ScheduledContentManager.shared.reloadFromConfig(appConfig.scheduledContentTasks)
    }

    func removeScheduledTasks(matchingPromptContains token: String) -> Int {
        let before = appConfig.scheduledContentTasks.count
        appConfig.scheduledContentTasks.removeAll { $0.userPrompt.localizedCaseInsensitiveContains(token) }
        let removed = before - appConfig.scheduledContentTasks.count
        guard removed > 0 else { return 0 }

        appConfig.updatedAt = Date()
        save()
        ScheduledContentManager.shared.reloadFromConfig(appConfig.scheduledContentTasks)
        return removed
    }

    func setScheduledTaskActive(taskId: UUID, isActive: Bool) {
        guard let idx = appConfig.scheduledContentTasks.firstIndex(where: { $0.id == taskId }) else { return }
        appConfig.scheduledContentTasks[idx].isActive = isActive
        appConfig.updatedAt = Date()
        save()
        ScheduledContentManager.shared.reloadFromConfig(appConfig.scheduledContentTasks)
    }

    func setAllScheduledTasksActive(_ isActive: Bool) {
        guard !appConfig.scheduledContentTasks.isEmpty else { return }
        for idx in appConfig.scheduledContentTasks.indices {
            appConfig.scheduledContentTasks[idx].isActive = isActive
        }
        appConfig.updatedAt = Date()
        save()
        ScheduledContentManager.shared.reloadFromConfig(appConfig.scheduledContentTasks)
    }

    func markScheduledTaskExecuted(taskId: UUID, at date: Date = Date()) {
        guard let idx = appConfig.scheduledContentTasks.firstIndex(where: { $0.id == taskId }) else { return }
        appConfig.scheduledContentTasks[idx].lastExecutedAt = date
        appConfig.scheduledContentTasks[idx].executionCount += 1
        appConfig.updatedAt = Date()
        save()
    }
    
    func logDeliveryAttempt(_ result: DeliveryResult) {
        // Store delivery results for debugging/analytics
        // For now, we'll add this to the generated content history metadata
        // In future, could add separate deliveryLog array to AppConfig
        print("📦 Delivery result for task \(result.taskId):")
        print("   Attempted: \(result.attemptedChannels.map(\.rawValue).joined(separator: ", "))")
        print("   Successful: \(result.successfulChannels.map(\.rawValue).joined(separator: ", "))")
        if !result.failures.isEmpty {
            print("   Failures:")
            for failure in result.failures {
                print("     - \(failure.channel.rawValue): \(failure.reason)")
            }
        }
    }

    func appendGeneratedContent(_ item: GeneratedContentItem, historyLimit: Int = 200) {
        appConfig.generatedContentHistory.insert(item, at: 0)
        if appConfig.generatedContentHistory.count > historyLimit {
            appConfig.generatedContentHistory = Array(appConfig.generatedContentHistory.prefix(historyLimit))
        }
        appConfig.updatedAt = Date()
        save()
    }

    func recentGeneratedContent(limit: Int = 20) -> [GeneratedContentItem] {
        Array(appConfig.generatedContentHistory.prefix(limit))
    }

    func trackSuggestedActionsPresented(_ actions: [SuggestedActionItem], contentType: ScheduledContentType) {
        guard !actions.isEmpty else { return }
        for action in actions {
            upsertLearningStat(actionType: action.type, contentType: contentType) { stat in
                stat.presentationCount += 1
            }
        }
        appConfig.updatedAt = Date()
        save()
    }

    func pendingSuggestedActions(limit: Int = 20) -> [(contentBody: String, contentType: ScheduledContentType, action: SuggestedActionItem)] {
        var results: [(contentBody: String, contentType: ScheduledContentType, action: SuggestedActionItem)] = []

        for item in appConfig.generatedContentHistory {
            let pending = item.suggestedActions.filter { $0.acceptedAt == nil && $0.rejectedAt == nil }
            for action in pending {
                results.append((contentBody: item.body, contentType: item.contentType, action: action))
                if results.count >= limit {
                    return results
                }
            }
        }

        return results
    }

    func latestSuggestedAction() -> (contentBody: String, contentType: ScheduledContentType, action: SuggestedActionItem)? {
        pendingSuggestedActions(limit: 1).first
    }

    func findSuggestedAction(actionId: UUID) -> (contentBody: String, contentType: ScheduledContentType, action: SuggestedActionItem)? {
        guard let contentIndex = appConfig.generatedContentHistory.firstIndex(where: { item in
            item.suggestedActions.contains(where: { $0.id == actionId })
        }), let actionIndex = appConfig.generatedContentHistory[contentIndex].suggestedActions.firstIndex(where: { $0.id == actionId }) else {
            return nil
        }

        return (
            contentBody: appConfig.generatedContentHistory[contentIndex].body,
            contentType: appConfig.generatedContentHistory[contentIndex].contentType,
            action: appConfig.generatedContentHistory[contentIndex].suggestedActions[actionIndex]
        )
    }

    func acceptSuggestedAction(actionId: UUID) {
        recordSuggestedActionResponse(actionId: actionId, accepted: true)
    }
    
    func rejectSuggestedAction(actionId: UUID) {
        recordSuggestedActionResponse(actionId: actionId, accepted: false)
    }
    
    func recordSuggestedActionResponse(actionId: UUID, accepted: Bool) {
        guard let contentIndex = appConfig.generatedContentHistory.firstIndex(where: { item in
            item.suggestedActions.contains(where: { $0.id == actionId })
        }) else { return }

        guard let actionIndex = appConfig.generatedContentHistory[contentIndex].suggestedActions.firstIndex(where: { $0.id == actionId }) else { return }

        let action = appConfig.generatedContentHistory[contentIndex].suggestedActions[actionIndex]
        appConfig.generatedContentHistory[contentIndex].suggestedActions[actionIndex].acceptedAt = accepted ? Date() : nil
        appConfig.generatedContentHistory[contentIndex].suggestedActions[actionIndex].rejectedAt = accepted ? nil : Date()

        upsertLearningStat(actionType: action.type, contentType: appConfig.generatedContentHistory[contentIndex].contentType) { stat in
            if accepted {
                stat.acceptanceCount += 1
            } else {
                stat.rejectionCount += 1
            }
        }

        appConfig.updatedAt = Date()
        save()
    }

    func learningStat(actionType: SuggestedActionType, contentType: ScheduledContentType) -> ActionLearningStat? {
        appConfig.actionLearningStats.first {
            $0.actionType == actionType && $0.contentType == contentType
        }
    }

    func recordAutoExecution(actionType: SuggestedActionType, contentType: ScheduledContentType) {
        upsertLearningStat(actionType: actionType, contentType: contentType) { stat in
            stat.presentationCount += 1
            stat.acceptanceCount += 1
        }
        appConfig.updatedAt = Date()
        save()
    }

    private func upsertLearningStat(
        actionType: SuggestedActionType,
        contentType: ScheduledContentType,
        mutate: (inout ActionLearningStat) -> Void
    ) {
        if let idx = appConfig.actionLearningStats.firstIndex(where: {
            $0.actionType == actionType && $0.contentType == contentType
        }) {
            mutate(&appConfig.actionLearningStats[idx])
        } else {
            var stat = ActionLearningStat(actionType: actionType, contentType: contentType)
            mutate(&stat)
            appConfig.actionLearningStats.append(stat)
        }
    }

    // MARK: - Import / Validation

    func importPanelConfigV2(jsonText: String, fallbackTabId: UUID? = nil) throws {
        let panel = try SchemaValidationService.shared.validatePanelConfigV2(jsonText: jsonText)

        let tabUUID = fallbackTabId
            ?? UUID(uuidString: panel.tabId)
            ?? appConfig.tabs.first(where: { $0.isEnabled })?.id

        guard let targetTabId = tabUUID else {
            throw SchemaValidationError.missingField("targetTabId")
        }

        let mappedType: WorkspacePanelType
        switch panel.source.resource {
        case "mail.messages":
            mappedType = panel.source.provider == "microsoft" ? .microsoftEmail : .appleMail
        case "calendar.events":
            mappedType = .appleCalendar
        case "reminders.tasks":
            mappedType = .appleReminders
        case "health.summary":
            mappedType = .healthSummary
        default:
            mappedType = .customWidgetBoard
        }

        addPanel(
            to: targetTabId,
            panelType: mappedType,
            displayName: panel.name,
            provider: mapProvider(panel.source.provider),
            accountIdentifier: panel.source.accountId
        )
    }

    private func mapProvider(_ value: String) -> EmailProvider? {
        switch value.lowercased() {
        case "microsoft": return .microsoft
        case "apple": return .apple
        case "other", "custom", "google": return .other
        default: return nil
        }
    }

    // MARK: - Persistence

    func save() {
        do {
            let data = try JSONEncoder().encode(appConfig)
            userDefaults.set(data, forKey: appConfigKey)
        } catch {
            print("Failed to save app config: \(error)")
        }
    }

    private func load() {
        guard let data = userDefaults.data(forKey: appConfigKey) else { return }
        do {
            appConfig = try JSONDecoder().decode(AppConfig.self, from: data)
        } catch {
            print("Failed to load app config: \(error)")
            appConfig = .tellmiDefault
        }
    }
}
