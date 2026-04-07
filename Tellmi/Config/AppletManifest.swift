//
//  AppletManifest.swift
//  Tellmi
//
//  Applet panel capability declaration schema.
//  Unified architecture: all panels are applets with display size preferences.
//

import Foundation

struct AppletManifest: Codable, Identifiable, Hashable {
    let id: String
    let name: String
    let version: String
    let author: String?
    let description: String?
    
    let provides: ProvidesCapabilities
    let requires: RequiresCapabilities
    
    // Display preferences (unified widget/panel architecture)
    let displayPreference: DisplayPreference?
    
    struct ProvidesCapabilities: Codable, Hashable {
        let dataNamespaces: [String]
        let actions: [String]
        let triggers: [String]
        
        init(dataNamespaces: [String] = [], actions: [String] = [], triggers: [String] = []) {
            self.dataNamespaces = dataNamespaces
            self.actions = actions
            self.triggers = triggers
        }
    }
    
    struct RequiresCapabilities: Codable, Hashable {
        let platformServices: [String]
        let permissions: [String]
        let dataNamespaces: [String]
        
        init(platformServices: [String] = [], permissions: [String] = [], dataNamespaces: [String] = []) {
            self.platformServices = platformServices
            self.permissions = permissions
            self.dataNamespaces = dataNamespaces
        }
    }
    
    struct DisplayPreference: Codable, Hashable {
        let defaultSize: DisplaySize
        let supportsExpansion: Bool
        let minSize: DisplaySize?
        let maxSize: DisplaySize?
        
        init(defaultSize: DisplaySize, supportsExpansion: Bool = false, minSize: DisplaySize? = nil, maxSize: DisplaySize? = nil) {
            self.defaultSize = defaultSize
            self.supportsExpansion = supportsExpansion
            self.minSize = minSize
            self.maxSize = maxSize
        }
    }
    
    enum DisplaySize: String, Codable, Hashable {
        case compact    // Dashboard item (was "widget")
        case medium     // Half-screen panel
        case full       // Full workspace panel
        case flexible   // Can adapt to any size
    }
}

// MARK: - Sample Manifests

extension AppletManifest {
    
    // Compact panel (was "widget")
    static let quoteSample = AppletManifest(
        id: "com.tellmi.quote",
        name: "Daily Quote",
        version: "1.0.0",
        author: "Tellmi Team",
        description: "Motivational quotes delivered daily",
        provides: ProvidesCapabilities(
            dataNamespaces: ["quotes.daily"],
            actions: ["generateQuote"],
            triggers: ["quoteGenerated"]
        ),
        requires: RequiresCapabilities(
            platformServices: ["scheduler"],
            permissions: ["notifications"]
        ),
        displayPreference: DisplayPreference(
            defaultSize: .compact,
            supportsExpansion: true,  // Can expand to show favorites
            maxSize: .medium
        )
    )
    
    // Flexible panel (compact by default, expandable to full)
    static let waterTrackerSample = AppletManifest(
        id: "com.tellmi.water",
        name: "Water Tracker",
        version: "1.0.0",
        author: "Tellmi Team",
        description: "Track daily water intake with goals",
        provides: ProvidesCapabilities(
            dataNamespaces: ["water.daily", "water.history"],
            actions: ["logWater", "setGoal"],
            triggers: ["goalReached"]
        ),
        requires: RequiresCapabilities(
            platformServices: ["scheduler", "dataStore"],
            permissions: ["notifications"]
        ),
        displayPreference: DisplayPreference(
            defaultSize: .compact,
            supportsExpansion: true,
            maxSize: .full  // Can expand to show weekly history + insights
        )
    )
    
    // Full panel (workspace area)
    static let mealPlanSample = AppletManifest(
        id: "com.tellmi.mealplan",
        name: "Meal Planner",
        version: "1.0.0",
        author: "Tellmi Team",
        description: "Weekly meal planning with grocery lists",
        provides: ProvidesCapabilities(
            dataNamespaces: ["meals.weekly", "meals.grocery_list", "meals.nutrition"],
            actions: ["generateMealPlan", "createGroceryList"],
            triggers: ["mealPlanGenerated", "groceryListUpdated"]
        ),
        requires: RequiresCapabilities(
            platformServices: ["scheduler", "dataStore", "nlp"],
            permissions: ["calendar.read", "health.read"],
            dataNamespaces: ["calendar.events", "health.dietary"]
        ),
        displayPreference: DisplayPreference(
            defaultSize: .full,  // Needs space for meal grid
            supportsExpansion: false,
            minSize: .medium
        )
    )
    
    // Cross-applet communication example
    static let shoppingListSample = AppletManifest(
        id: "com.tellmi.shopping",
        name: "Shopping List",
        version: "1.0.0",
        author: "Tellmi Team",
        description: "Smart shopping lists with meal plan integration",
        provides: ProvidesCapabilities(
            dataNamespaces: ["shopping.list", "shopping.purchased"],
            actions: ["createList", "addItem", "markPurchased"],
            triggers: ["listUpdated", "itemPurchased"]
        ),
        requires: RequiresCapabilities(
            platformServices: ["dataStore"],
            permissions: ["notifications", "location"],
            dataNamespaces: ["meals.grocery_list"]  // Subscribes to meal planner!
        ),
        displayPreference: DisplayPreference(
            defaultSize: .medium,
            supportsExpansion: true,
            maxSize: .full
        )
    )
    
    // Email panel (existing workspace panel)
    static let emailSample = AppletManifest(
        id: "com.tellmi.email",
        name: "Email",
        version: "1.0.0",
        author: "Tellmi Team",
        description: "Unified email inbox for Microsoft accounts",
        provides: ProvidesCapabilities(
            dataNamespaces: ["email.inbox", "email.sent"],
            actions: ["sendEmail", "replyEmail"],
            triggers: ["emailReceived", "emailSent"]
        ),
        requires: RequiresCapabilities(
            platformServices: ["auth", "dataStore"],
            permissions: ["microsoft.email"]
        ),
        displayPreference: DisplayPreference(
            defaultSize: .full,
            supportsExpansion: false
        )
    )
    
    // Workspace panels (real functionality)
    static let emailWorkspace = AppletManifest(
        id: "com.tellmi.email.workspace",
        name: "Email",
        version: "1.0.0",
        author: "Tellmi Team",
        description: "Unified email inbox with Microsoft 365 integration",
        provides: ProvidesCapabilities(
            dataNamespaces: ["email.inbox", "email.sent", "email.drafts"],
            actions: ["sendEmail", "replyEmail", "forwardEmail", "createDraft"],
            triggers: ["emailReceived", "emailSent"]
        ),
        requires: RequiresCapabilities(
            platformServices: ["auth", "dataStore"],
            permissions: ["microsoft.email"]
        ),
        displayPreference: DisplayPreference(
            defaultSize: .full,
            supportsExpansion: false
        )
    )
    
    static let calendarWorkspace = AppletManifest(
        id: "com.tellmi.calendar.workspace",
        name: "Calendar",
        version: "1.0.0",
        author: "Tellmi Team",
        description: "Unified calendar with Microsoft 365 and Apple Calendar integration",
        provides: ProvidesCapabilities(
            dataNamespaces: ["calendar.events", "calendar.upcoming"],
            actions: ["createEvent", "updateEvent", "deleteEvent"],
            triggers: ["eventCreated", "eventUpdated", "eventSoon"]
        ),
        requires: RequiresCapabilities(
            platformServices: ["dataStore", "scheduler"],
            permissions: ["microsoft.calendar", "apple.calendar"],
            dataNamespaces: ["email.inbox"]  // Can create events from emails
        ),
        displayPreference: DisplayPreference(
            defaultSize: .full,
            supportsExpansion: false
        )
    )
    
    static let tasksWorkspace = AppletManifest(
        id: "com.tellmi.tasks.workspace",
        name: "Tasks",
        version: "1.0.0",
        author: "Tellmi Team",
        description: "Unified task manager with Microsoft To Do and Apple Reminders",
        provides: ProvidesCapabilities(
            dataNamespaces: ["tasks.list", "tasks.completed"],
            actions: ["createTask", "completeTask", "updateTask"],
            triggers: ["taskCreated", "taskCompleted", "taskDue"]
        ),
        requires: RequiresCapabilities(
            platformServices: ["dataStore", "scheduler"],
            permissions: ["microsoft.tasks", "apple.reminders"],
            dataNamespaces: ["email.inbox", "calendar.events"]  // Can create tasks from email/events
        ),
        displayPreference: DisplayPreference(
            defaultSize: .full,
            supportsExpansion: false
        )
    )
    
    // All samples
    static let allSamples: [AppletManifest] = [
        quoteSample,
        waterTrackerSample,
        mealPlanSample,
        shoppingListSample,
        emailSample
    ]
    
    // Workspace panels
    static let workspacePanels: [AppletManifest] = [
        emailWorkspace,
        calendarWorkspace,
        tasksWorkspace
    ]
}

// MARK: - Validation Helpers

extension AppletManifest {
    var isValid: Bool {
        !id.isEmpty &&
        !name.isEmpty &&
        !version.isEmpty &&
        isValidVersion(version)
    }
    
    private func isValidVersion(_ version: String) -> Bool {
        let components = version.split(separator: ".")
        return components.count == 3 && components.allSatisfy { Int($0) != nil }
    }
    
    var requiresDataSharing: Bool {
        !requires.dataNamespaces.isEmpty
    }
    
    var providesDataSharing: Bool {
        !provides.dataNamespaces.isEmpty
    }
    
    var isNetworkEffectEnabled: Bool {
        // Applet contributes to network effects if it shares data
        requiresDataSharing || providesDataSharing
    }
}
