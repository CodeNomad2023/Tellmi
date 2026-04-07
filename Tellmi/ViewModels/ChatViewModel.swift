//
//  ChatViewModel.swift
//  Tellmi
//
//  Handles chat messages and executes AI commands.
//

import Foundation
import Combine

@MainActor
class ChatViewModel: ObservableObject {
    @Published var messages: [ChatMessage] = []
    @Published var isProcessing = false
    
    private let aiService = AIService.shared
    private let panelRegistry = PanelRegistry.shared
    private let tabManager = TabManager.shared
    
    private let messagesKey = "com.tellmi.chat.messages"
    private let userDefaults = UserDefaults.standard
    
    // Track last created panel for conversation context
    private var lastCreatedPanelId: UUID?
    private var lastCreatedPanelTitle: String?
    
    init() {
        loadMessages()
        
        // Add welcome message if no messages exist
        if messages.isEmpty {
            messages.append(ChatMessage(
                text: "Hi! I'm Tellmi. Tell me what you'd like to track or see, and I'll build it for you.",
                sender: .assistant,
                timestamp: Date()
            ))
            saveMessages()
        }
    }
    
    // MARK: - Message Handling
    
    func sendMessage(_ text: String) async {
        // Validate message length
        if text.count > 500 {
            messages.append(ChatMessage(
                text: text,
                sender: .user,
                timestamp: Date()
            ))
            messages.append(ChatMessage(
                text: "⚠️ Message too long (\(text.count) characters). Please keep messages under 500 characters for best results.",
                sender: .assistant,
                timestamp: Date()
            ))
            saveMessages()
            return
        }
        
        // Add user message
        messages.append(ChatMessage(
            text: text,
            sender: .user,
            timestamp: Date()
        ))
        saveMessages()
        
        isProcessing = true
        
        print("💬 User message: \(text)")
        
        let lower = text.lowercased()
        print("🔍 Checking for test command: '\(lower)'")
        
        // Debug command: test schedules
        if lower.contains("test schedule") || lower == "test" {
            print("🧪 TEST COMMAND DETECTED!")
            await testSchedulesNow()
            isProcessing = false
            return
        }
        
        print("🔍 Not a test command, checking for schedule parse...")
        
        // Check for reset command (e.g., "reset water counter", "reset water to 0")
        if lower.contains("reset") {
            if await handleResetCommand(text, lower: lower) {
                isProcessing = false
                return
            }
        }
        
        // Check for schedule request first
        if let parsed = try? ScheduleParser.parse(text) {
            await handleScheduleRequest(parsed, originalText: text)
            isProcessing = false
            return
        }
        
        do {
            // Build context
            let lastPanelContext: (UUID, String)?
            if let lastId = lastCreatedPanelId, let lastTitle = lastCreatedPanelTitle {
                lastPanelContext = (lastId, lastTitle)
            } else {
                lastPanelContext = nil
            }
            
            let authService = MicrosoftAuthService.shared
            let context = RequestContext(
                existingPanels: Array(panelRegistry.panels.values),
                existingTabs: tabManager.tabs,
                activeTab: tabManager.tabs.first(where: { $0.id == tabManager.activeTabId }),
                lastCreatedPanel: lastPanelContext,
                microsoftAccounts: authService.accounts.map { (id: $0.id, name: $0.displayName) }
            )
            
            print("🤖 Calling AI service...")
            
            // Get AI response
            let response = try await aiService.interpretRequest(text, context: context)
            
            print("✅ AI response received: \(response.message)")
            
            // Execute commands
            await executeCommands(response.commands)
            
            // Add assistant message
            messages.append(ChatMessage(
                text: response.message,
                sender: .assistant,
                timestamp: Date()
            ))
            
        } catch {
            // Error message
            print("❌ Chat error: \(error)")
            print("❌ Error type: \(type(of: error))")
            print("❌ Localized: \(error.localizedDescription)")
            
            messages.append(ChatMessage(
                text: "Sorry, I encountered an error: \(error.localizedDescription)",
                sender: .assistant,
                timestamp: Date()
            ))
        }
        
        saveMessages()
        isProcessing = false
    }
    
    // MARK: - Schedule Handling
    
    private func testSchedulesNow() async {
        print("🧪 Testing all active schedules NOW")
        
        messages.append(ChatMessage(
            text: "🧪 Running all active schedules now...",
            sender: .assistant,
            timestamp: Date()
        ))
        saveMessages()
        
        await ScheduledContentManager.shared.runAllActiveTasksNow()
        
        messages.append(ChatMessage(
            text: "✅ Test complete! Check your notifications.",
            sender: .assistant,
            timestamp: Date()
        ))
        saveMessages()
        
        print("✅ Schedule test complete")
    }
    
    private func handleScheduleRequest(_ parsed: ParsedScheduledRequest, originalText: String) async {
        print("📅 Creating scheduled content: \(parsed.contentType)")
        
        do {
            let task = try ScheduledContentManager.shared.createTask(from: originalText)
            print("✅ Task created: \(task.id)")
            
            // Add to config and reload manager
            let result = AppConfigEngine.shared.addScheduledTask(task)
            print("✅ Task added to config: \(result)")
            
            let confirmMessage: String
            
            switch result {
            case .added:
                let timeStr = formatTime(parsed.schedule.time)
                let freqStr = parsed.schedule.frequency == .daily ? "daily" : "weekly"
                
                let contentDesc = parsed.contentType == .quote ? "a motivational quote" :
                                 parsed.contentType == .mealPlan ? "a meal plan" :
                                 parsed.contentType == .summary ? "a summary" :
                                 parsed.contentType == .weatherBrief ? "a weather brief" :
                                 "scheduled content"
                
                confirmMessage = "✅ Schedule created! I'll send you \(contentDesc) \(freqStr) at \(timeStr)."
                
            case .duplicate:
                confirmMessage = "You already have this schedule set up. Want to modify it instead?"
            }
            
            print("💬 Sending confirmation: \(confirmMessage)")
            
            messages.append(ChatMessage(
                text: confirmMessage,
                sender: .assistant,
                timestamp: Date()
            ))
            saveMessages()
            
            print("✅ Schedule handling complete")
        } catch {
            print("❌ Failed to create schedule: \(error)")
            print("❌ Error type: \(type(of: error))")
            print("❌ Error details: \(error.localizedDescription)")
            
            messages.append(ChatMessage(
                text: "Sorry, I couldn't create that schedule. Error: \(error.localizedDescription)",
                sender: .assistant,
                timestamp: Date()
            ))
            saveMessages()
        }
    }
    
    private func formatTime(_ time: ScheduledTimeOfDay) -> String {
        let hour12 = time.hour == 0 ? 12 : (time.hour > 12 ? time.hour - 12 : time.hour)
        let ampm = time.hour < 12 ? "AM" : "PM"
        if time.minute == 0 {
            return "\(hour12) \(ampm)"
        } else {
            return String(format: "%d:%02d %@", hour12, time.minute, ampm)
        }
    }
    
    // MARK: - Reset Command
    
    private func handleResetCommand(_ text: String, lower: String) async -> Bool {
        print("🔄 Checking for reset command")
        
        // Find counter panels that match the reset request
        var matchedPanel: AppletPanel?
        
        // Try to find panel by name in the message
        for panel in panelRegistry.panels.values {
            guard panel.config.type == .counter else { continue }
            
            let panelName = panel.config.title.lowercased()
            if lower.contains(panelName) || lower.contains(panel.config.dataBinding.namespace) {
                matchedPanel = panel
                break
            }
        }
        
        // If no specific panel mentioned but only one counter exists, use that
        if matchedPanel == nil {
            let counters = panelRegistry.panels.values.filter { $0.config.type == .counter }
            if counters.count == 1 {
                matchedPanel = counters.first
            }
        }
        
        guard let panel = matchedPanel else {
            print("⚠️ No matching counter panel found for reset")
            messages.append(ChatMessage(
                text: "I couldn't find a counter to reset. Try 'reset [counter name]' like 'reset water counter'.",
                sender: .assistant,
                timestamp: Date()
            ))
            saveMessages()
            return true
        }
        
        // Reset the counter
        var updatedState = panel.state
        updatedState.currentValue = AnyCodable(0.0)
        updatedState.lastUpdate = Date()
        panelRegistry.updateState(panelId: panel.id, state: updatedState)
        
        print("✅ Counter reset: \(panel.config.title)")
        
        messages.append(ChatMessage(
            text: "✅ \(panel.config.title) reset to 0.",
            sender: .assistant,
            timestamp: Date()
        ))
        saveMessages()
        
        return true
    }
    
    // MARK: - Persistence
    
    private func saveMessages() {
        do {
            let encoder = JSONEncoder()
            let data = try encoder.encode(messages)
            userDefaults.set(data, forKey: messagesKey)
        } catch {
            print("❌ Failed to save messages: \(error)")
        }
    }
    
    private func loadMessages() {
        guard let data = userDefaults.data(forKey: messagesKey) else { return }
        
        do {
            let decoder = JSONDecoder()
            messages = try decoder.decode([ChatMessage].self, from: data)
        } catch {
            print("❌ Failed to load messages: \(error)")
        }
    }
    
    // MARK: - Command Execution
    
    private func executeCommands(_ commands: [Command]) async {
        print("🔵 Executing \(commands.count) commands")
        for (index, cmd) in commands.enumerated() {
            print("   Command \(index + 1): type=\(cmd.type)")
        }
        
        var createdPanelId: UUID?
        
        for command in commands {
            switch command.type {
            case "create_panel":
                createdPanelId = await executeCreatePanel(command)
                
            case "create_tab":
                await executeCreateTab(command)
                
            case "modify_panel":
                await executeModifyPanel(command)
                
            case "add_panel_to_tab":
                await executeAddPanelToTab(command, panelId: createdPanelId)
                
            case "remove_panel_from_tab":
                await executeRemovePanelFromTab(command)
                
            case "rename_tab":
                await executeRenameTab(command)
                
            case "delete_panel":
                await executeDeletePanel(command)
                
            case "delete_tab":
                await executeDeleteTab(command)
                
            case "capability_gap":
                await executeCapabilityGap(command)
                
            default:
                print("❌ Unknown command type: \(command.type)")
            }
        }
    }
    
    // MARK: - Command Implementations
    
    private func executeCreatePanel(_ command: Command) async -> UUID? {
        guard let configJSON = command.panelConfig else {
            print("❌ No panel config in create_panel command")
            return nil
        }
        
        // Parse panel type
        guard let typeString = configJSON.type,
              let panelType = PanelType(rawValue: typeString) else {
            print("❌ Invalid panel type")
            return nil
        }
        
        // Parse data source
        let dataSource: DataSource
        let sourceString = configJSON.dataBinding?.source ?? "manual"
        switch sourceString {
        case "manual": dataSource = .manual
        case "calendar": dataSource = .calendar
        case "tasks": dataSource = .tasks
        case "email": dataSource = .email
        case "health": dataSource = .health
        default: dataSource = .manual
        }
        
        // Create data binding
        let namespace = configJSON.dataBinding?.namespace ?? "\(typeString).data"
        var dataBinding = DataBinding(
            source: dataSource,
            namespace: namespace,
            currentValue: configJSON.dataBinding?.currentValue.map { AnyCodable($0) },
            goalValue: configJSON.dataBinding?.goalValue.map { AnyCodable($0) },
            unit: configJSON.dataBinding?.unit
        )
        
        // Set increment amount if provided
        if let incrementAmount = configJSON.dataBinding?.incrementAmount {
            dataBinding.incrementAmount = incrementAmount
        }
        
        // Set metadata if provided (for HealthKit panels)
        if let metadata = configJSON.dataBinding?.metadata {
            dataBinding.metadata = metadata
        }
        
        // Parse display config from AI response
        let displayConfig: DisplayConfig
        if let displayJSON = configJSON.displayConfig {
            // Parse layout type
            let layoutType: LayoutType
            switch displayJSON.layout?.lowercased() {
            case "numeric": layoutType = .numeric
            case "list": layoutType = .list
            case "text": layoutType = .text
            default: layoutType = .auto
            }
            
            // Parse elements
            var elements: [DisplayElement] = []
            if let elementsJSON = displayJSON.elements {
                for elementJSON in elementsJSON {
                    // Parse element type
                    guard let elementType = DisplayElement.ElementType(rawValue: elementJSON.type) else {
                        print("⚠️ Unknown element type: \(elementJSON.type)")
                        continue
                    }
                    
                    // Parse style
                    var style: ElementStyle?
                    if let styleJSON = elementJSON.style {
                        style = ElementStyle(
                            size: styleJSON.size.map { CGFloat($0) },
                            weight: styleJSON.weight,
                            color: styleJSON.color,
                            lineLimit: styleJSON.lineLimit,
                            alignment: styleJSON.alignment,
                            lineStyle: styleJSON.lineStyle,
                            cornerRadius: styleJSON.cornerRadius.map { CGFloat($0) },
                            padding: styleJSON.padding.map { CGFloat($0) }
                        )
                    }
                    
                    let element = DisplayElement(
                        type: elementType,
                        binding: elementJSON.binding ?? "",
                        style: style,
                        data: elementJSON.data
                    )
                    elements.append(element)
                }
            }
            
            displayConfig = DisplayConfig(
                layout: layoutType,
                elements: elements
            )
            
            print("📐 Created display config: \(layoutType) with \(elements.count) elements")
            for (i, el) in elements.enumerated() {
                print("   Element \(i+1): type=\(el.type.rawValue), binding=\(el.binding)")
                if let data = el.data {
                    print("      data keys: \(data.keys)")
                }
            }
        } else {
            // Default: simple numeric layout
            displayConfig = DisplayConfig(
                layout: .numeric,
                elements: []
            )
        }
        
        // Create panel config
        var config = AppletPanelConfig(
            type: panelType,
            title: configJSON.title ?? "New Panel",
            displayConfig: displayConfig,
            dataBinding: dataBinding
        )
        
        config.subtitle = configJSON.subtitle
        config.icon = configJSON.icon
        config.color = configJSON.color
        
        print("🎨 Creating panel with color: \(configJSON.color ?? "default")")
        
        // Set tap action based on type
        if panelType == .counter {
            config.interactionConfig.tapAction = .increment
        }
        
        // For Microsoft panels, bind to account
        // BUT: Only if dataSource is .email or .integration (not .calendar/.tasks = Apple)
        let isMicrosoftDataSource: Bool
        switch dataSource {
        case .email, .integration:
            isMicrosoftDataSource = true
        default:
            isMicrosoftDataSource = false
        }
        
        let shouldBindMicrosoftAccount = [.email, .calendar, .onedrive].contains(panelType) &&
                                         isMicrosoftDataSource
        
        if shouldBindMicrosoftAccount {
            let authService = MicrosoftAuthService.shared
            print("🔗 Binding Microsoft panel. Accounts: \(authService.accounts.count)")
            
            // Check if AI provided accountId
            let targetAccountId: String?
            if let aiAccountId = configJSON.accountId {
                targetAccountId = aiAccountId
                print("   AI specified accountId: \(aiAccountId)")
            } else if let selectedId = authService.selectedAccountId {
                targetAccountId = selectedId
                print("   Using selected accountId: \(selectedId)")
            } else {
                targetAccountId = nil
                print("   No account available")
            }
            
            if let accountId = targetAccountId,
               let account = authService.accounts.first(where: { $0.id == accountId }) {
                config.accountId = accountId
                config.accountName = account.displayName
                print("✅ Bound panel to account: \(account.displayName) (id: \(accountId))")
                
                // Update title to include account name
                if config.title == "Email" {
                    config.title = "\(account.displayName) Email"
                } else if config.title == "Calendar" {
                    config.title = "\(account.displayName) Calendar"
                } else if config.title == "OneDrive" {
                    config.title = "\(account.displayName) OneDrive"
                }
            } else {
                print("⚠️ No account found (panels will prompt for auth)")
            }
        }
        
        // Determine renderer type
        if panelType == .email {
            config.rendererType = "email"
        } else if panelType == .onedrive {
            config.rendererType = "onedrive"
        } else if panelType == .calendar {
            config.rendererType = config.accountId != nil ? "calendar.microsoft" : "calendar.apple"
        } else if panelType == .tasks {
            config.rendererType = config.accountId != nil ? "tasks.microsoft" : "reminders"
        } else if panelType == .health {
            config.rendererType = "health.steps"
        } else if [.counter, .text, .quote].contains(panelType) {
            config.rendererType = "counter"
        } else if panelType == .progress {
            config.rendererType = "progress"
        } else if panelType == .checklist {
            config.rendererType = "checklist"
        }
        
        print("🎯 Panel rendererType: \(config.rendererType ?? "nil (will infer)")")
        
        // Create panel
        let panel = AppletPanel(config: config)
        panelRegistry.register(panel: panel)
        
        print("✅ Created panel: \(config.title) (id: \(panel.id))")
        
        // Track for conversation context
        lastCreatedPanelId = panel.id
        lastCreatedPanelTitle = config.title
        
        return panel.id
    }
    
    private func executeCreateTab(_ command: Command) async {
        print("🔵 executeCreateTab called")
        print("   Command: \(command)")
        
        guard let name = command.tabName else {
            print("❌ No tab name in create_tab command")
            print("   Command was: \(command)")
            return
        }
        
        let icon = command.tabIcon ?? "folder.fill"
        
        print("📑 Creating tab: \(name) with icon: \(icon)")
        let tab = tabManager.createTab(name: name, icon: icon)
        tabManager.activeTabId = tab.id
        tabManager.saveActiveTab()
        
        print("✅ Created tab: \(name) (id: \(tab.id))")
        print("   Total tabs now: \(tabManager.tabs.count)")
    }
    
    private func executeAddPanelToTab(_ command: Command, panelId: UUID?) async {
        // Find target tab
        let targetTab: UserTab?
        if let tabName = command.tabName {
            targetTab = tabManager.tabs.first { $0.name.lowercased() == tabName.lowercased() }
        } else {
            targetTab = tabManager.tabs.first { $0.id == tabManager.activeTabId }
        }
        
        guard let tab = targetTab else {
            print("❌ Target tab not found: \(command.tabName ?? "active")")
            return
        }
        
        // Determine which panel to add
        let resolvedPanelId: UUID?
        
        if let panelId = panelId {
            // Use provided panel ID (from previous create_panel)
            resolvedPanelId = panelId
        } else if let panelName = command.panelName {
            // Find panel by name
            let panel = panelRegistry.panels.values.first { 
                $0.config.title.lowercased() == panelName.lowercased() 
            }
            resolvedPanelId = panel?.id
            if panel == nil {
                print("❌ Panel not found with name: \(panelName)")
                return
            }
        } else {
            // Try to use last created panel
            resolvedPanelId = lastCreatedPanelId
        }
        
        guard let finalPanelId = resolvedPanelId else {
            print("⚠️ Add panel to tab: no panel specified")
            return
        }
        
        tabManager.addPanel(panelId: finalPanelId, to: tab.id)
        print("✅ Added panel to tab: \(tab.name)")
    }
    
    private func executeModifyPanel(_ command: Command) async {
        guard let panelIdString = command.panelId,
              let panelId = UUID(uuidString: panelIdString) else {
            print("❌ Invalid panel ID for modify")
            return
        }
        
        guard var panel = panelRegistry.panels[panelId] else {
            print("❌ Panel not found: \(panelIdString)")
            return
        }
        
        // Handle modifications - all fields optional
        if let configJSON = command.panelConfig {
            // Update title if provided
            if let title = configJSON.title, !title.isEmpty {
                panel.config.title = title
            }
            
            // Update icon if provided
            if let icon = configJSON.icon {
                panel.config.icon = icon
            }
            
            // Update color if provided
            if let color = configJSON.color {
                panel.config.color = color
                print("🎨 Updated panel color to: \(color)")
            }
            
            // Update displayConfig if provided (CRITICAL FOR LAYOUT CHANGES)
            if let displayJSON = configJSON.displayConfig {
                // Parse layout type
                let layoutType: LayoutType
                switch displayJSON.layout?.lowercased() {
                case "numeric": layoutType = .numeric
                case "list": layoutType = .list
                case "text": layoutType = .text
                default: layoutType = .auto
                }
                
                // Parse elements
                var elements: [DisplayElement] = []
                if let elementsJSON = displayJSON.elements {
                    for elementJSON in elementsJSON {
                        guard let elementType = DisplayElement.ElementType(rawValue: elementJSON.type) else {
                            print("⚠️ Unknown element type: \(elementJSON.type)")
                            continue
                        }
                        
                        var style: ElementStyle?
                        if let styleJSON = elementJSON.style {
                            style = ElementStyle(
                                size: styleJSON.size.map { CGFloat($0) },
                                weight: styleJSON.weight,
                                color: styleJSON.color,
                                lineLimit: styleJSON.lineLimit,
                                alignment: styleJSON.alignment,
                                lineStyle: styleJSON.lineStyle,
                                cornerRadius: styleJSON.cornerRadius.map { CGFloat($0) },
                                padding: styleJSON.padding.map { CGFloat($0) }
                            )
                        }
                        
                        let element = DisplayElement(
                            type: elementType,
                            binding: elementJSON.binding ?? "",
                            style: style,
                            data: elementJSON.data
                        )
                        elements.append(element)
                    }
                }
                
                panel.config.displayConfig = DisplayConfig(
                    layout: layoutType,
                    elements: elements
                )
                
                print("📐 Updated display config: \(layoutType) with \(elements.count) elements")
            }
            
            // Update data binding values
            if let dataBinding = configJSON.dataBinding {
                if let currentValue = dataBinding.currentValue {
                    panel.state.currentValue = AnyCodable(currentValue)
                }
                
                if let goalValue = dataBinding.goalValue {
                    panel.config.dataBinding.goalValue = AnyCodable(goalValue)
                }
                
                if let unit = dataBinding.unit {
                    panel.config.dataBinding.unit = unit
                }
                
                if let incrementAmount = dataBinding.incrementAmount {
                    panel.config.dataBinding.incrementAmount = incrementAmount
                    print("➕ Updated increment amount to: \(incrementAmount)")
                }
            }
        }
        
        panel.updatedAt = Date()
        
        // Update via registry method (handles save + platform write)
        panelRegistry.update(panelId: panelId, config: panel.config)
        
        print("✅ Modified panel: \(panel.config.title)")
        print("   Color: \(panel.config.color ?? "nil")")
        print("   Increment: \(panel.config.dataBinding.incrementAmount ?? 1.0)")
        
        // Debug: Check what's actually in registry now
        if let updatedPanel = panelRegistry.panels[panelId] {
            print("   Registry confirms color: \(updatedPanel.config.color ?? "nil")")
        }
    }
    
    private func executeRemovePanelFromTab(_ command: Command) async {
        // TODO: Implement when needed
        print("⚠️ Remove panel from tab not implemented yet")
    }
    
    private func executeRenameTab(_ command: Command) async {
        guard let tabName = command.tabName,
              let newName = command.newName else {
            print("❌ Missing tab name or new name")
            return
        }
        
        guard let tab = tabManager.tabs.first(where: { $0.name.lowercased() == tabName.lowercased() }) else {
            print("❌ Tab not found: \(tabName)")
            return
        }
        
        tabManager.renameTab(tabId: tab.id, newName: newName)
        print("✅ Renamed tab: \(tabName) → \(newName)")
    }
    
    private func executeDeletePanel(_ command: Command) async {
        guard let panelIdString = command.panelId,
              let panelId = UUID(uuidString: panelIdString) else {
            print("❌ Invalid panel ID")
            return
        }
        
        // Remove from all tabs first
        for tab in tabManager.tabs {
            if tab.panelReferences.contains(panelId) {
                tabManager.removePanel(panelId: panelId, from: tab.id)
            }
        }
        
        // Delete from registry
        panelRegistry.delete(panelId: panelId)
        print("✅ Deleted panel: \(panelId)")
    }
    
    private func executeDeleteTab(_ command: Command) async {
        guard let tabName = command.tabName else {
            print("❌ No tab name in delete_tab command")
            return
        }
        
        guard let tab = tabManager.tabs.first(where: { $0.name.lowercased() == tabName.lowercased() }) else {
            print("❌ Tab not found: \(tabName)")
            return
        }
        
        tabManager.deleteTab(tabId: tab.id)
        print("✅ Deleted tab: \(tabName)")
    }
    
    // MARK: - Capability Gap (Patent Feature #3)
    
    private func executeCapabilityGap(_ command: Command) async {
        print("🚧 Capability gap detected")
        
        guard let feature = command.feature,
              let category = command.category,
              let userMessage = command.userMessage else {
            print("❌ Missing required fields in capability_gap command")
            return
        }
        
        // Check if analytics is enabled
        let analyticsEnabled = UserDefaults.standard.object(forKey: "privacy.analytics") as? Bool ?? true
        
        // Store user's feature request for notifications
        FeatureRequestManager.shared.addRequest(
            featureName: feature,
            userPrompt: userMessage
        )
        
        // Log to Firebase
        do {
            try await FirebaseService.shared.logFeatureRequest(
                feature: feature,
                category: category,
                userMessage: userMessage,
                context: [
                    "existingPanels": panelRegistry.panels.count,
                    "existingTabs": tabManager.tabs.count
                ]
            )
            
            // Get demand count
            let demandCount = try await FirebaseService.shared.getFeatureRequestCount(feature: feature)
            
            print("✅ Feature request logged: \(feature) (demand: \(demandCount))")
            print("📋 Added to user's feature request list")
            
            // Note: The AI already generated the user-friendly message
            // We don't need to add another message here
            
        } catch {
            print("❌ Failed to log feature request: \(error)")
            print("❌ Error type: \(type(of: error))")
            print("❌ Error details: \(error.localizedDescription)")
            // Continue anyway - don't block the user
        }
        
        // If analytics is disabled, add a helpful note
        if !analyticsEnabled {
            messages.append(ChatMessage(
                text: "💡 Tip: I'm tracking this request locally, but to help prioritize it and notify you when it's ready, enable \"Share Usage Analytics\" in Settings → Privacy & Data.",
                sender: .assistant,
                timestamp: Date()
            ))
            saveMessages()
        }
    }
}

// MARK: - Chat Message Model

struct ChatMessage: Identifiable, Codable {
    let id: UUID
    let text: String
    let sender: MessageSender
    let timestamp: Date
    
    init(text: String, sender: MessageSender, timestamp: Date) {
        self.id = UUID()
        self.text = text
        self.sender = sender
        self.timestamp = timestamp
    }
    
    enum MessageSender: String, Codable {
        case user
        case assistant
    }
}
