//
//  AppConfig.swift
//  Tellmi
//
//  App-level schema for multi-screen navigation + workspace panels.
//

import Foundation

struct AppConfig: Codable, Hashable {
    let id: UUID
    var appName: String
    var tabs: [AppTabConfig]

    // Legacy field kept for backward compatibility
    var emailPanels: [EmailPanelConfig]

    // New universal panel model: any panel can live on any tab
    var workspacePanels: [WorkspacePanelConfig]

    var defaultTabId: UUID?
    var scheduledContentTasks: [ScheduledContentTask]
    var generatedContentHistory: [GeneratedContentItem]
    var actionLearningStats: [ActionLearningStat]
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        appName: String = "Tellmi",
        tabs: [AppTabConfig],
        emailPanels: [EmailPanelConfig] = [],
        workspacePanels: [WorkspacePanelConfig] = [],
        defaultTabId: UUID? = nil,
        scheduledContentTasks: [ScheduledContentTask] = [],
        generatedContentHistory: [GeneratedContentItem] = [],
        actionLearningStats: [ActionLearningStat] = [],
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.appName = appName
        self.tabs = tabs
        self.emailPanels = emailPanels
        self.workspacePanels = workspacePanels
        self.defaultTabId = defaultTabId
        self.scheduledContentTasks = scheduledContentTasks
        self.generatedContentHistory = generatedContentHistory
        self.actionLearningStats = actionLearningStats
        self.updatedAt = updatedAt
    }

    enum CodingKeys: String, CodingKey {
        case id, appName, tabs, emailPanels, workspacePanels, defaultTabId, scheduledContentTasks, generatedContentHistory, actionLearningStats, updatedAt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        appName = try container.decode(String.self, forKey: .appName)
        tabs = try container.decode([AppTabConfig].self, forKey: .tabs)
        emailPanels = try container.decodeIfPresent([EmailPanelConfig].self, forKey: .emailPanels) ?? []
        workspacePanels = try container.decodeIfPresent([WorkspacePanelConfig].self, forKey: .workspacePanels) ?? []
        defaultTabId = try container.decodeIfPresent(UUID.self, forKey: .defaultTabId)
        scheduledContentTasks = try container.decodeIfPresent([ScheduledContentTask].self, forKey: .scheduledContentTasks) ?? []
        generatedContentHistory = try container.decodeIfPresent([GeneratedContentItem].self, forKey: .generatedContentHistory) ?? []
        actionLearningStats = try container.decodeIfPresent([ActionLearningStat].self, forKey: .actionLearningStats) ?? []
        updatedAt = try container.decode(Date.self, forKey: .updatedAt)

        // One-time migration fallback for old configs that only had emailPanels.
        if workspacePanels.isEmpty,
           let emailTabId = tabs.first(where: { $0.screen.type == .email })?.id {
            workspacePanels = emailPanels.map {
                let type: WorkspacePanelType = ($0.provider == .apple) ? .appleMail : .microsoftEmail
                return WorkspacePanelConfig(
                    tabId: emailTabId,
                    displayName: $0.displayName,
                    aliases: $0.aliases,
                    panelType: type,
                    provider: $0.provider,
                    accountIdentifier: $0.accountIdentifier,
                    isEnabled: $0.isEnabled
                )
            }
        }
    }
}

struct AppTabConfig: Codable, Hashable, Identifiable {
    let id: UUID
    var displayName: String
    var aliases: [String]
    var icon: String
    var screen: AppScreenConfig
    var isEnabled: Bool

    var title: String {
        get { displayName }
        set { displayName = newValue }
    }

    init(
        id: UUID = UUID(),
        displayName: String,
        aliases: [String] = [],
        icon: String,
        screen: AppScreenConfig,
        isEnabled: Bool = true
    ) {
        self.id = id
        self.displayName = displayName
        self.aliases = aliases
        self.icon = icon
        self.screen = screen
        self.isEnabled = isEnabled
    }

    enum CodingKeys: String, CodingKey {
        case id, displayName, aliases, title, icon, screen, isEnabled
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(displayName, forKey: .displayName)
        try container.encode(aliases, forKey: .aliases)
        try container.encode(icon, forKey: .icon)
        try container.encode(screen, forKey: .screen)
        try container.encode(isEnabled, forKey: .isEnabled)
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        if let displayName = try container.decodeIfPresent(String.self, forKey: .displayName) {
            self.displayName = displayName
        } else {
            self.displayName = try container.decode(String.self, forKey: .title)
        }
        aliases = try container.decodeIfPresent([String].self, forKey: .aliases) ?? []
        icon = try container.decode(String.self, forKey: .icon)
        screen = try container.decode(AppScreenConfig.self, forKey: .screen)
        isEnabled = try container.decode(Bool.self, forKey: .isEnabled)
    }
}

struct WorkspacePanelConfig: Codable, Hashable, Identifiable {
    let id: UUID
    var tabId: UUID
    var displayName: String
    var aliases: [String]
    var panelType: WorkspacePanelType
    var provider: EmailProvider?
    var accountIdentifier: String?
    var isEnabled: Bool

    init(
        id: UUID = UUID(),
        tabId: UUID,
        displayName: String,
        aliases: [String] = [],
        panelType: WorkspacePanelType,
        provider: EmailProvider? = nil,
        accountIdentifier: String? = nil,
        isEnabled: Bool = true
    ) {
        self.id = id
        self.tabId = tabId
        self.displayName = displayName
        self.aliases = aliases
        self.panelType = panelType
        self.provider = provider
        self.accountIdentifier = accountIdentifier
        self.isEnabled = isEnabled
    }
}

enum WorkspacePanelType: String, Codable, Hashable {
    case microsoftEmail
    case appleMail
    case appleCalendar
    case appleReminders
    case healthSummary
    case customWidgetBoard
}

struct EmailPanelConfig: Codable, Hashable, Identifiable {
    let id: UUID
    var displayName: String
    var aliases: [String]
    var provider: EmailProvider
    var accountIdentifier: String
    var isEnabled: Bool

    init(
        id: UUID = UUID(),
        displayName: String,
        aliases: [String] = [],
        provider: EmailProvider,
        accountIdentifier: String,
        isEnabled: Bool = true
    ) {
        self.id = id
        self.displayName = displayName
        self.aliases = aliases
        self.provider = provider
        self.accountIdentifier = accountIdentifier
        self.isEnabled = isEnabled
    }
}

enum EmailProvider: String, Codable, Hashable {
    case microsoft
    case apple
    case other
}

struct AppScreenConfig: Codable, Hashable {
    var type: AppScreenType
    var title: String?
    var metadata: [String: String]?
}

enum AppScreenType: String, Codable, Hashable {
    case dashboard
    case email
    case calendar
    case tasks
    case custom
}

// MARK: - Scheduled Content (Phase 1)

struct ScheduledContentTask: Codable, Hashable, Identifiable {
    let id: UUID
    var userPrompt: String
    var contentType: ScheduledContentType
    var schedule: ScheduledContentSchedule
    var deliveryChannels: [ScheduledDeliveryChannel]
    var actionSuggestionEnabled: Bool
    var createdAt: Date
    var lastExecutedAt: Date?
    var executionCount: Int
    var isActive: Bool

    init(
        id: UUID = UUID(),
        userPrompt: String,
        contentType: ScheduledContentType,
        schedule: ScheduledContentSchedule,
        deliveryChannels: [ScheduledDeliveryChannel] = [.notification],
        actionSuggestionEnabled: Bool = true,
        createdAt: Date = Date(),
        lastExecutedAt: Date? = nil,
        executionCount: Int = 0,
        isActive: Bool = true
    ) {
        self.id = id
        self.userPrompt = userPrompt
        self.contentType = contentType
        self.schedule = schedule
        self.deliveryChannels = deliveryChannels
        self.actionSuggestionEnabled = actionSuggestionEnabled
        self.createdAt = createdAt
        self.lastExecutedAt = lastExecutedAt
        self.executionCount = executionCount
        self.isActive = isActive
    }
}

enum ScheduledContentType: String, Codable, Hashable {
    case quote
    case mealPlan
    case summary
    case weatherBrief
    case custom
}

enum ScheduledDeliveryChannel: String, Codable, Hashable {
    case notification
    case widget
    case overlay
}

struct ScheduledContentSchedule: Codable, Hashable {
    var frequency: ScheduledFrequency
    var time: ScheduledTimeOfDay
    var daysOfWeek: [Int]? // 1=Sunday ... 7=Saturday when weekly
    var timezone: String

    init(
        frequency: ScheduledFrequency,
        time: ScheduledTimeOfDay,
        daysOfWeek: [Int]? = nil,
        timezone: String = TimeZone.current.identifier
    ) {
        self.frequency = frequency
        self.time = time
        self.daysOfWeek = daysOfWeek
        self.timezone = timezone
    }
}

enum ScheduledFrequency: String, Codable, Hashable {
    case daily
    case weekly
}

struct ScheduledTimeOfDay: Codable, Hashable {
    var hour: Int
    var minute: Int
}

struct GeneratedContentItem: Codable, Hashable, Identifiable {
    let id: UUID
    var taskId: UUID
    var contentType: ScheduledContentType
    var body: String
    var generatedAt: Date
    var deliveredChannels: [ScheduledDeliveryChannel]
    var suggestedActions: [SuggestedActionItem]

    init(
        id: UUID = UUID(),
        taskId: UUID,
        contentType: ScheduledContentType,
        body: String,
        generatedAt: Date = Date(),
        deliveredChannels: [ScheduledDeliveryChannel] = [.notification],
        suggestedActions: [SuggestedActionItem] = []
    ) {
        self.id = id
        self.taskId = taskId
        self.contentType = contentType
        self.body = body
        self.generatedAt = generatedAt
        self.deliveredChannels = deliveredChannels
        self.suggestedActions = suggestedActions
    }
}

enum SuggestedActionType: String, Codable, Hashable {
    case addToFavorites
    case createWidget
    case openThirdPartyApp
    case addToCalendar
    case createReminder
}

struct SuggestedActionItem: Codable, Hashable, Identifiable {
    let id: UUID
    var type: SuggestedActionType
    var title: String
    var parameters: [String: String]
    var presentedAt: Date?
    var acceptedAt: Date?
    var rejectedAt: Date?

    init(
        id: UUID = UUID(),
        type: SuggestedActionType,
        title: String,
        parameters: [String: String] = [:],
        presentedAt: Date? = Date(),
        acceptedAt: Date? = nil,
        rejectedAt: Date? = nil
    ) {
        self.id = id
        self.type = type
        self.title = title
        self.parameters = parameters
        self.presentedAt = presentedAt
        self.acceptedAt = acceptedAt
        self.rejectedAt = rejectedAt
    }
}

struct ActionLearningStat: Codable, Hashable, Identifiable {
    let id: UUID
    var actionType: SuggestedActionType
    var contentType: ScheduledContentType
    var presentationCount: Int
    var acceptanceCount: Int
    var rejectionCount: Int

    var acceptanceRate: Double {
        guard presentationCount > 0 else { return 0 }
        return Double(acceptanceCount) / Double(presentationCount)
    }

    var shouldAutoExecute: Bool {
        presentationCount >= 5 && acceptanceRate >= 0.75
    }

    var shouldStopSuggesting: Bool {
        presentationCount >= 5 && acceptanceRate <= 0.25
    }

    init(
        id: UUID = UUID(),
        actionType: SuggestedActionType,
        contentType: ScheduledContentType,
        presentationCount: Int = 0,
        acceptanceCount: Int = 0,
        rejectionCount: Int = 0
    ) {
        self.id = id
        self.actionType = actionType
        self.contentType = contentType
        self.presentationCount = presentationCount
        self.acceptanceCount = acceptanceCount
        self.rejectionCount = rejectionCount
    }
}

extension AppConfig {
    static var tellmiDefault: AppConfig {
        let homeId = UUID()
        let emailId = UUID()
        let calendarId = UUID()
        let tasksId = UUID()

        return AppConfig(
            appName: "Tellmi",
            tabs: [
                AppTabConfig(
                    id: homeId,
                    displayName: "Home",
                    icon: "square.grid.2x2.fill",
                    screen: AppScreenConfig(type: .dashboard, title: "Home", metadata: nil)
                ),
                AppTabConfig(
                    id: emailId,
                    displayName: "Email",
                    icon: "envelope.fill",
                    screen: AppScreenConfig(type: .email, title: "Email", metadata: nil)
                ),
                AppTabConfig(
                    id: calendarId,
                    displayName: "Calendar",
                    icon: "calendar",
                    screen: AppScreenConfig(type: .calendar, title: "Calendar", metadata: nil)
                ),
                AppTabConfig(
                    id: tasksId,
                    displayName: "Tasks",
                    icon: "checkmark.circle.fill",
                    screen: AppScreenConfig(type: .tasks, title: "Tasks", metadata: nil)
                )
            ],
            emailPanels: [
                EmailPanelConfig(displayName: "Apple Mail", provider: .apple, accountIdentifier: "apple-mail")
            ],
            workspacePanels: [
                WorkspacePanelConfig(tabId: emailId, displayName: "Apple Mail", panelType: .appleMail, provider: .apple, accountIdentifier: "apple-mail"),
                WorkspacePanelConfig(tabId: calendarId, displayName: "Apple Calendar", panelType: .appleCalendar, provider: .apple, accountIdentifier: "apple-calendar"),
                WorkspacePanelConfig(tabId: tasksId, displayName: "Apple Reminders", panelType: .appleReminders, provider: .apple, accountIdentifier: "apple-reminders")
            ]
        )
    }
}
