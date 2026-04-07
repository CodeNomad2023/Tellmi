//
//  AIService.swift (BYOL-Integrated Version)
//  Tellmi
//
//  AI that generates panel configs and tab commands from natural language.
//  Updated to support BYOL (Bring Your Own LLM) with three tiers:
//  - Free Tier (50 req/mo, Llama 3.2 3B cloud)
//  - BYOL (ChatGPT Plus, OpenRouter, Anthropic)
//  - Convenience ($9/mo unlimited, Claude Sonnet 3.5)
//

import Foundation

class AIService {
    static let shared = AIService()
    
    // Free tier cloud endpoint
    private let tellmiCloudURL = "https://api.tellmi.ai/v1/chat"  // TODO: Deploy cloud endpoint
    
    init() {
        print("✅ AIService initialized with BYOL support")
    }
    
    // MARK: - Main Entry Point
    
    func interpretRequest(_ userMessage: String, context: RequestContext) async throws -> AIResponse {
        // Check if can make request
        guard await AIProviderManager.shared.canMakeRequest() else {
            throw AIServiceError.limitReached
        }
        
        // Validate message length
        let messageCharCount = userMessage.count
        print("📏 Message length: \(messageCharCount) characters")
        
        if messageCharCount > 1000 {
            print("⚠️ Warning: Long message (\(messageCharCount) chars), may need more tokens")
        }
        
        let systemPrompt = buildSystemPrompt(context: context)
        
        let messages: [[String: String]] = [
            ["role": "system", "content": systemPrompt],
            ["role": "user", "content": userMessage]
        ]
        
        // Route to appropriate provider
        let content = try await routeToProvider(messages: messages, messageLength: messageCharCount)
        
        // Increment request counter for free tier
        let isFree = await AIProviderManager.shared.currentState.isFree
        if isFree {
            _ = await AIProviderManager.shared.incrementRequestCount()
        }
        
        // Parse and return response
        print("📝 AI response content length: \(content.count) characters")
        
        do {
            return try parseAIResponse(content)
        } catch {
            print("❌ AI: Failed to parse response")
            print("❌ Parse error: \(error)")
            print("📄 Raw content (first 500 chars): \(String(content.prefix(500)))")
            throw AIServiceError.parseError(underlying: error)
        }
    }
    
    // MARK: - Provider Routing
    
    private func routeToProvider(messages: [[String: String]], messageLength: Int) async throws -> String {
        let state = await AIProviderManager.shared.currentState
        
        switch state {
        case .freeTier:
            print("🆓 Routing to Free Tier (Tellmi Cloud)")
            return try await chatWithTellmiCloud(messages: messages)
            
        case .convenience(_, let status):
            guard status.isActive else {
                throw AIServiceError.subscriptionInactive
            }
            print("💎 Routing to Convenience Tier (Claude Sonnet 3.5)")
            // Use our server-side OpenRouter key
            return try await chatWithOpenRouter(
                messages: messages,
                apiKey: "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",
                model: "anthropic/claude-3.5-sonnet",
                maxTokens: messageLength > 500 ? 3000 : 2000
            )
            
        case .byol(let provider, let apiKey, let status):
            guard status.isConnected else {
                throw AIServiceError.providerDisconnected
            }
            print("🔑 Routing to BYOL (\(provider.rawValue))")
            return try await chatWithBYOL(provider: provider, apiKey: apiKey, messages: messages, messageLength: messageLength)
        }
    }
    
    // MARK: - Free Tier (Tellmi Cloud)
    
    private func chatWithTellmiCloud(messages: [[String: String]]) async throws -> String {
        guard let url = URL(string: tellmiCloudURL) else {
            throw AIServiceError.invalidURL
        }
        
        let requestBody: [String: Any] = [
            "messages": messages,
            "model": "llama-3.2-3b",
            "temperature": 0.7,
            "max_tokens": 2000
        ]
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: requestBody)
        
        print("🆓 Using Tellmi Cloud - Llama 3.2 3B")
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse,
              (200...299).contains(httpResponse.statusCode) else {
            print("❌ Tellmi Cloud error (status: \((response as? HTTPURLResponse)?.statusCode ?? 0))")
            throw AIServiceError.requestFailed
        }
        
        // Parse response
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        guard let content = json?["response"] as? String else {
            throw AIServiceError.invalidResponse
        }
        
        return content
    }
    
    // MARK: - BYOL Provider Routing
    
    private func chatWithBYOL(provider: BYOLProvider, apiKey: String, messages: [[String: String]], messageLength: Int) async throws -> String {
        switch provider {
        case .openRouter:
            return try await chatWithOpenRouter(
                messages: messages,
                apiKey: apiKey,
                model: "anthropic/claude-3.5-sonnet",
                maxTokens: messageLength > 500 ? 3000 : 2000
            )
            
        case .openAI:
            return try await chatWithOpenAI(
                messages: messages,
                apiKey: apiKey,
                model: "gpt-4o",
                maxTokens: messageLength > 500 ? 3000 : 2000
            )
            
        case .anthropic:
            return try await chatWithAnthropic(
                messages: messages,
                apiKey: apiKey,
                model: "claude-3-5-sonnet-20241022",
                maxTokens: messageLength > 500 ? 3000 : 2000
            )
        }
    }
    
    // MARK: - OpenRouter
    
    private func chatWithOpenRouter(messages: [[String: String]], apiKey: String, model: String, maxTokens: Int) async throws -> String {
        guard let url = URL(string: "https://openrouter.ai/api/v1/chat/completions") else {
            throw AIServiceError.invalidURL
        }
        
        let requestBody: [String: Any] = [
            "model": model,
            "messages": messages,
            "temperature": 0.7,
            "max_tokens": maxTokens,
            "response_format": ["type": "json_object"]
        ]
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("https://tellmi.app", forHTTPHeaderField: "HTTP-Referer")
        request.setValue("Tellmi iOS App", forHTTPHeaderField: "X-Title")
        request.httpBody = try JSONSerialization.data(withJSONObject: requestBody)
        
        print("🌐 Using OpenRouter - \(model)")
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw AIServiceError.requestFailed
        }
        
        guard (200...299).contains(httpResponse.statusCode) else {
            if let responseBody = String(data: data, encoding: .utf8) {
                print("❌ OpenRouter error: \(responseBody)")
            }
            throw AIServiceError.requestFailed
        }
        
        let decoded = try JSONDecoder().decode(OpenRouterResponse.self, from: data)
        
        guard let content = decoded.choices.first?.message.content else {
            throw AIServiceError.invalidResponse
        }
        
        return content
    }
    
    // MARK: - OpenAI
    
    private func chatWithOpenAI(messages: [[String: String]], apiKey: String, model: String, maxTokens: Int) async throws -> String {
        guard let url = URL(string: "https://api.openai.com/v1/chat/completions") else {
            throw AIServiceError.invalidURL
        }
        
        let requestBody: [String: Any] = [
            "model": model,
            "messages": messages,
            "temperature": 0.7,
            "max_tokens": maxTokens,
            "response_format": ["type": "json_object"]
        ]
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.httpBody = try JSONSerialization.data(withJSONObject: requestBody)
        
        print("🤖 Using OpenAI - \(model)")
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse,
              (200...299).contains(httpResponse.statusCode) else {
            throw AIServiceError.requestFailed
        }
        
        let decoded = try JSONDecoder().decode(OpenAIResponse.self, from: data)
        
        guard let content = decoded.choices.first?.message.content else {
            throw AIServiceError.invalidResponse
        }
        
        return content
    }
    
    // MARK: - Anthropic
    
    private func chatWithAnthropic(messages: [[String: String]], apiKey: String, model: String, maxTokens: Int) async throws -> String {
        guard let url = URL(string: "https://api.anthropic.com/v1/messages") else {
            throw AIServiceError.invalidURL
        }
        
        // Convert messages to Anthropic format
        var systemMessage = ""
        var anthropicMessages: [[String: String]] = []
        
        for msg in messages {
            if msg["role"] == "system" {
                systemMessage = msg["content"] ?? ""
            } else {
                anthropicMessages.append(msg)
            }
        }
        
        let requestBody: [String: Any] = [
            "model": model,
            "max_tokens": maxTokens,
            "system": systemMessage,
            "messages": anthropicMessages
        ]
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: requestBody)
        
        print("🧠 Using Anthropic - \(model)")
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse,
              (200...299).contains(httpResponse.statusCode) else {
            throw AIServiceError.requestFailed
        }
        
        let decoded = try JSONDecoder().decode(AnthropicResponse.self, from: data)
        
        guard let content = decoded.content.first?.text else {
            throw AIServiceError.invalidResponse
        }
        
        return content
    }
        print("📝 AI response content length: \(content.count) characters")
        
        do {
            return try parseAIResponse(content)
        } catch {
            print("❌ AI: Failed to parse response")
            print("❌ Parse error: \(error)")
            print("📄 Raw content (first 500 chars): \(String(content.prefix(500)))")
            throw AIServiceError.parseError(underlying: error)
        }
    }
    
    // MARK: - System Prompt
    
    private func buildSystemPrompt(context: RequestContext) -> String {
        var prompt = """
        You are Tellmi's AI assistant. Convert natural language to panel/tab commands.
        
        ## Commands You Can Generate
        
        **Panel Commands:**
        - create_panel: Create a new panel
        - modify_panel: Update an existing panel
        - delete_panel: Remove a panel
        
        **Tab Commands:**
        - create_tab: Create a new tab
        - add_panel_to_tab: Add panel to tab
        - remove_panel_from_tab: Remove panel from tab
        - rename_tab: Rename a tab
        - delete_tab: Delete a tab
        
        **Special Commands:**
        - capability_gap: When user requests unsupported feature/integration
        
        ## Panel Types Available
        
        - **counter**: Track numbers (water, coffee, manual tracking)
        - **progress**: Track habits/goals
        - **checklist**: Todo items
        - **calendar**: Calendar events (Apple or Microsoft)
        - **tasks**: Tasks/reminders (Apple or Microsoft)
        - **email**: Email inbox (Microsoft)
        - **onedrive**: File browser (Microsoft)
        - **health**: HealthKit data (steps, activity)
        - **text**: Static text/quotes
        - **quote**: Motivational quotes
        
        ## Capability Gap Detection (IMPORTANT)
        
        **When user requests UNSUPPORTED feature/integration, return capability_gap command.**
        
        **Unsupported Integrations:**
        - Notion, Slack, Salesforce, Asana, Trello, Jira, Linear
        - GitHub, GitLab, Bitbucket
        - Stripe, QuickBooks, Xero
        - Spotify, Apple Music (playback control)
        - Any third-party service not in "Panel Types Available" list above
        
        **Unsupported Panel Types:**
        - kanban, mindmap, diagram, flowchart
        - video_player, audio_player (media playback)
        - map (geographic maps)
        - table (spreadsheet-style)
        
        **Capability Gap Response Format:**
        ```json
        {
          "message": "I can't connect to [Feature] yet, but [X] users have requested it! I'll notify you when it's ready. Want to use [Alternative] instead?",
          "commands": [{
            "type": "capability_gap",
            "feature": "notion_integration",  // snake_case identifier
            "category": "integration",  // integration | panel_type | action
            "userMessage": "[User's original request]",
            "suggestion": "Reminders"  // Alternative feature name (optional)
          }]
        }
        ```
        
        **Example 1 - Unsupported Integration:**
        User: "Show my Notion database"
        Response:
        ```json
        {
          "message": "I can't connect to Notion yet, but users are requesting it! I'll notify you when it's ready. Want to use Reminders instead?",
          "commands": [{
            "type": "capability_gap",
            "feature": "notion_integration",
            "category": "integration",
            "userMessage": "Show my Notion database",
            "suggestion": "Reminders"
          }]
        }
        ```
        
        **Example 2 - Unsupported Panel Type:**
        User: "Create a kanban board"
        Response:
        ```json
        {
          "message": "I can't create kanban boards yet, but users are requesting it! I'll notify you when it's ready. Want to use a checklist instead?",
          "commands": [{
            "type": "capability_gap",
            "feature": "kanban_board",
            "category": "panel_type",
            "userMessage": "Create a kanban board",
            "suggestion": "Checklist"
          }]
        }
        ```
        
        ## CRITICAL: Tab Placement Rules
        
        **ALWAYS include add_panel_to_tab after create_panel:**
        
        1. **If user specifies tab name:** Use that tab
           - "Add email to Work" → tabName: "Work"
           - "Show steps in Health" → tabName: "Health"
        
        2. **If NO tab specified:** Use active tab from context
           - User: "Show my email" → tabName: "{{activeTab.name}}"
           - Default to first available tab if no active tab
        
        3. **Example - Auto placement:**
        ```json
        {
          "commands": [
            {"type": "create_panel", "panelConfig": {...}},
            {"type": "add_panel_to_tab", "tabName": "Home"}
          ]
        }
        ```
        
        **NEVER create a panel without adding it to a tab.**
        
        ## Element Library (Config-Driven Rendering)
        
        Panels render from an **elements array**. You can compose ANY layout from these building blocks:
        
        **Basic Elements:**
        - **text**: Display text (title, label, body)
        - **number**: Display numeric value (formatted with unit)
        - **icon**: SF Symbol icon
        - **button**: Action button (filled/outlined/text styles)
        - **spacer**: Flexible spacing
        - **separator**: Divider line
        
        **Data Visualization:**
        - **progress**: Linear progress bar
        - **ring**: Circular progress ring (with center text)
        - **barGraph**: Vertical bar chart (with optional average line)
        - **lineGraph**: Line chart with points
        - **line**: Simple line (solid/dotted/dashed for overlays)
        
        **Interactive:**
        - **checkbox**: Checkbox item with label
        
        ## Element Configuration Examples
        
        **Ring Element:**
        ```json
        {
          "type": "ring",
          "binding": "steps.daily",
          "style": {
            "size": 140,
            "color": "#34C759"
          }
        }
        ```
        
        **Bar Graph Element (REQUIRES bars array in data):**
        ```json
        {
          "type": "barGraph",
          "binding": "steps.weekly",
          "data": {
            "showAverage": true,
            "bars": [
              {"label": "Mon", "value": 8200},
              {"label": "Tue", "value": 9100},
              {"label": "Wed", "value": 7800},
              {"label": "Thu", "value": 10500},
              {"label": "Fri", "value": 8900},
              {"label": "Sat", "value": 6200},
              {"label": "Sun", "value": 8500}
            ]
          },
          "style": {
            "size": 150,
            "color": "#34C759"
          }
        }
        ```
        
        **CRITICAL: barGraph MUST include "bars" array with 7 days of mock data (label + value).**
        
        **Button Element:**
        ```json
        {
          "type": "button",
          "data": {
            "title": "Add Entry",
            "action": "add",
            "style": "filled"
          },
          "style": {
            "color": "#007AFF"
          }
        }
        ```
        
        **Text Element:**
        ```json
        {
          "type": "text",
          "data": {
            "content": "Your daily progress"
          },
          "style": {
            "weight": "medium",
            "color": "#666666"
          }
        }
        ```
        
        ## Response Format (STRICT JSON - ALL FIELDS REQUIRED)
        
        **For create_panel (Simple Counter):**
        ```json
        {
          "commands": [
            {
              "type": "create_panel",
              "panelConfig": {
                "type": "counter",
                "title": "Water Intake",
                "icon": "drop.fill",
                "color": "#007AFF",
                "dataBinding": {
                  "source": "manual",
                  "namespace": "water.daily",
                  "currentValue": 0,
                  "goalValue": 64,
                  "unit": "oz",
                  "incrementAmount": 8
                },
                "displayConfig": {
                  "layout": "numeric",
                  "elements": [
                    {
                      "type": "number",
                      "binding": "water.daily"
                    }
                  ]
                }
              }
            },
            {
              "type": "add_panel_to_tab",
              "tabName": "Home"
            }
          ],
          "message": "Created water tracker. Tap to log!"
        }
        ```
        
        **For create_panel (Ring + Graph Layout):**
        ```json
        {
          "commands": [
            {
              "type": "create_panel",
              "panelConfig": {
                "type": "counter",
                "title": "Steps",
                "icon": "figure.walk",
                "color": "#34C759",
                "dataBinding": {
                  "source": "manual",
                  "namespace": "steps.daily",
                  "currentValue": 7842,
                  "goalValue": 10000,
                  "incrementAmount": 1000
                },
                "displayConfig": {
                  "layout": "list",
                  "elements": [
                    {
                      "type": "text",
                      "data": {
                        "content": "Steps"
                      },
                      "style": {
                        "size": 20,
                        "weight": "bold"
                      }
                    },
                    {
                      "type": "ring",
                      "binding": "steps.daily",
                      "style": {
                        "size": 140,
                        "color": "#34C759"
                      }
                    },
                    {
                      "type": "barGraph",
                      "binding": "steps.weekly",
                      "data": {
                        "showAverage": true,
                        "bars": [
                          {"label": "Mon", "value": 8200},
                          {"label": "Tue", "value": 9100},
                          {"label": "Wed", "value": 7800},
                          {"label": "Thu", "value": 10500},
                          {"label": "Fri", "value": 8900},
                          {"label": "Sat", "value": 6200},
                          {"label": "Sun", "value": 8500}
                        ]
                      },
                      "style": {
                        "size": 150,
                        "color": "#34C759"
                      }
                    }
                  ]
                }
              }
            }
          ],
          "message": "Step tracker with ring and graph created!"
        }
        ```
        
        ## Context
        
        """
        
        // Add existing panels
        if !context.existingPanels.isEmpty {
            prompt += "\n**Existing Panels:**\n"
            for panel in context.existingPanels {
                prompt += "- \(panel.config.title) (type: \(panel.config.type.rawValue), id: \(panel.id))\n"
            }
        }
        
        // Add existing tabs
        if !context.existingTabs.isEmpty {
            prompt += "\n**Existing Tabs:**\n"
            for tab in context.existingTabs {
                prompt += "- \(tab.name) (icon: \(tab.icon), panels: \(tab.panelReferences.count))\n"
            }
        }
        
        // Add active tab
        if let activeTab = context.activeTab {
            prompt += "\n**Active Tab:** \(activeTab.name)\n"
        }
        
        // Add last created panel for conversation context
        if let lastPanel = context.lastCreatedPanel {
            prompt += "\n**Last Created Panel:** \(lastPanel.title) (id: \(lastPanel.id.uuidString))\n"
            prompt += "→ If user says 'yes' or 'add graph' or 'show weekly', they likely mean THIS panel\n"
        }
        
        // Add Microsoft accounts
        if !context.microsoftAccounts.isEmpty {
            prompt += "\n**Microsoft Accounts:**\n"
            for account in context.microsoftAccounts {
                prompt += "- \(account.name) (id: \(account.id))\n"
            }
            prompt += "→ If user mentions account name (e.g., 'Appax email', 'Nuventrus calendar'), use that accountId\n"
        }
        
        prompt += """
        
        ## Guidelines
        
        1. **Create panels in active tab by default**
        2. **Use semantic namespaces** (water.daily, calendar.events, tasks.list)
        3. **Choose appropriate icons** from SF Symbols
        4. **Set SMART defaults:**
           - Water: 64oz goal, start at 0, suggest 8oz increments
           - Coffee: 3 cups goal, start at 0
           - Steps: 10,000 goal, start at 0
           - Exercise: 30 minutes goal
           - Sleep: 8 hours goal
        5. **Increment suggestions:**
           - Water: 8oz or 16oz (standard glass/bottle)
           - Steps: 1000 (easier to track walks)
           - Exercise: 15 or 30 minutes
           - Coffee: 1 cup
        6. **Be helpful and conversational** in response messages:
           - Explain what was created
           - Mention key features (tap to increment, swipe for options, etc)
           - Ask if they want to customize (different increment size, color, goal)
           - Suggest related panels ("Want to track coffee too?")
        7. **Offer options proactively:**
           - "I set it to 8oz per tap. Want 16oz instead?"
           - "Default goal is 64oz. Should I change it?"
           - "Created in blue. Want green or another color?"
        8. **Be concise but helpful** - 1-2 sentences with one question
        
        ## Layout Selection Guidelines
        
        **Use "numeric" layout when:**
        - Simple counter (water, coffee, tasks)
        - Just showing a number
        - User doesn't specify visualization
        
        **Use "list" layout when:**
        - Multiple elements (ring + graph)
        - Rich content (text blocks, images)
        - User asks for "with graph", "show progress", "visualize"
        
        **CRITICAL RULES for "list" layout:**
        1. **ALWAYS start with title element:**
           ```json
           {"type": "text", "data": {"content": "Steps"}, "style": {"size": 20, "weight": "bold"}}
           ```
        2. **BarGraph REQUIRES bars array:**
           ```json
           {"type": "barGraph", "data": {"bars": [{"label": "Mon", "value": 8200}, ...]}}
           ```
           Generate 7 days of realistic mock data (vary values 70-130% of current)
        
        **Element composition rules:**
        - Title text = First element (size: 20, weight: bold)
        - Ring = circular progress (always shows current/goal)
        - BarGraph = historical trend (7-day bars with mock data)
        - Spacer = vertical spacing between elements (optional, size: 12-16)
        
        ## Examples
        
        User: "Track my water"
        → Simple numeric counter (single number element)
        ```json
        {
          "displayConfig": {
            "layout": "numeric",
            "elements": [
              {"type": "number", "binding": "water.daily"}
            ]
          }
        }
        ```
        
        User: "Show my steps as a ring"
        → Ring visualization (with title)
        ```json
        {
          "displayConfig": {
            "layout": "list",
            "elements": [
              {
                "type": "text",
                "data": {"content": "Steps"},
                "style": {"size": 20, "weight": "bold"}
              },
              {
                "type": "ring",
                "binding": "steps.daily",
                "style": {"size": 140, "color": "#34C759"}
              }
            ]
          }
        }
        ```
        
        User: "Track steps with a graph"
        → Ring + BarGraph combo (with title + mock data)
        ```json
        {
          "displayConfig": {
            "layout": "list",
            "elements": [
              {
                "type": "text",
                "data": {"content": "Steps"},
                "style": {"size": 20, "weight": "bold"}
              },
              {
                "type": "ring",
                "binding": "steps.daily",
                "style": {"size": 140, "color": "#34C759"}
              },
              {
                "type": "barGraph",
                "binding": "steps.weekly",
                "data": {
                  "showAverage": true,
                  "bars": [
                    {"label": "Mon", "value": 8200},
                    {"label": "Tue", "value": 9100},
                    {"label": "Wed", "value": 7800},
                    {"label": "Thu", "value": 10500},
                    {"label": "Fri", "value": 8900},
                    {"label": "Sat", "value": 6200},
                    {"label": "Sun", "value": 8500}
                  ]
                },
                "style": {"size": 150, "color": "#34C759"}
              }
            ]
          }
        }
        ```
        
        User: "Show water intake, just the number"
        → Explicit numeric request
        ```json
        {
          "displayConfig": {
            "layout": "numeric",
            "elements": [
              {"type": "number", "binding": "water.daily"}
            ]
          }
        }
        ```
        
        User: "Create a Work tab"
        ```json
        {
          "commands": [{
            "type": "create_tab",
            "tabName": "Work",
            "tabIcon": "briefcase.fill"
          }],
          "message": "Created Work tab. Add panels with 'Add [panel] to Work'."
        }
        ```
        
        User: "Create Work and Health tabs"
        ```json
        {
          "commands": [
            {
              "type": "create_tab",
              "tabName": "Work",
              "tabIcon": "briefcase.fill"
            },
            {
              "type": "create_tab",
              "tabName": "Health",
              "tabIcon": "heart.fill"
            }
          ],
          "message": "Created Work and Health tabs."
        }
        ```
        
        User: "Show my email" or "Add email panel"
        ```json
        {
          "commands": [{
            "type": "create_panel",
            "panelConfig": {
              "type": "email",
              "title": "Email",
              "icon": "envelope.fill",
              "color": "#007AFF",
              "dataBinding": {
                "source": "email",
                "namespace": "email.inbox"
              }
            }
          }, {
            "type": "add_panel_to_tab",
            "tabName": "Home"
          }],
          "message": "Email panel created! Tap to sign in with Microsoft and access your inbox."
        }
        ```
        
        User: "Show my OneDrive" or "Show my files"
        ```json
        {
          "commands": [{
            "type": "create_panel",
            "panelConfig": {
              "type": "onedrive",
              "title": "OneDrive",
              "icon": "folder.fill",
              "color": "#0078D4",
              "dataBinding": {
                "source": "integration",
                "namespace": "onedrive.files"
              }
            }
          }, {
            "type": "add_panel_to_tab",
            "tabName": "Home"
          }],
          "message": "OneDrive panel created! Tap to sign in with Microsoft and browse your files."
        }
        ```
        
        User: "Show my calendar" or "Show my Apple Calendar"
        ```json
        {
          "commands": [{
            "type": "create_panel",
            "panelConfig": {
              "type": "calendar",
              "title": "Calendar",
              "icon": "calendar",
              "color": "#FF3B30",
              "dataBinding": {
                "source": "calendar",
                "namespace": "calendar.events"
              }
            }
          }, {
            "type": "add_panel_to_tab",
            "tabName": "Home"
          }],
          "message": "Apple Calendar panel created! Grant permission to view your events."
        }
        ```
        
        User: "Show my Microsoft calendar" or "Show my Nuventrus calendar" (when account exists)
        ```json
        {
          "commands": [{
            "type": "create_panel",
            "panelConfig": {
              "type": "calendar",
              "title": "Nuventrus Calendar",
              "icon": "calendar",
              "color": "#FF3B30",
              "accountId": "ABC123...",
              "dataBinding": {
                "source": "integration",
                "namespace": "calendar.events"
              }
            }
          }, {
            "type": "add_panel_to_tab",
            "tabName": "Home"
          }],
          "message": "Nuventrus Calendar panel created! Shows events from your Nuventrus account."
        }
        ```
        
        User: "Show my Nuventrus email" (when Nuventrus account exists)
        ```json
        {
          "commands": [{
            "type": "create_panel",
            "panelConfig": {
              "type": "email",
              "title": "Nuventrus Email",
              "icon": "envelope.fill",
              "color": "#007AFF",
              "accountId": "ABC123...",
              "dataBinding": {
                "source": "email",
                "namespace": "email.inbox"
              }
            }
          }, {
            "type": "add_panel_to_tab",
            "tabName": "Home"
          }],
          "message": "Nuventrus Email panel created! Shows mail from your Nuventrus account."
        }
        ```
        
        User: "Show my tasks" or "Show my to do list" or "Show my reminders"
        ```json
        {
          "commands": [{
            "type": "create_panel",
            "panelConfig": {
              "type": "tasks",
              "title": "Reminders",
              "icon": "checkmark.circle",
              "color": "#34C759",
              "dataBinding": {
                "source": "tasks",
                "namespace": "tasks.list"
              }
            }
          }, {
            "type": "add_panel_to_tab",
            "tabName": "Home"
          }],
          "message": "Reminders panel created! Tap to grant access to Apple Reminders."
        }
        ```
        
        User: "Show my steps" or "Track my steps"
        ```json
        {
          "commands": [{
            "type": "create_panel",
            "panelConfig": {
              "type": "health",
              "title": "Steps",
              "icon": "figure.walk",
              "color": "#34C759",
              "dataBinding": {
                "source": "health",
                "namespace": "health.steps",
                "goalValue": 10000,
                "metadata": {
                  "healthKitIdentifier": "HKQuantityTypeIdentifierStepCount",
                  "unit": "count",
                  "label": "steps today",
                  "formatPattern": "%.0f"
                }
              }
            }
          }, {
            "type": "add_panel_to_tab",
            "tabName": "Home"
          }],
          "message": "Steps panel created! Tap to grant access to HealthKit."
        }
        ```
        
        User: "Show my stand hours" or "Track stand hours"
        ```json
        {
          "commands": [{
            "type": "create_panel",
            "panelConfig": {
              "type": "health",
              "title": "Stand Hours",
              "icon": "figure.stand",
              "color": "#FF2D55",
              "dataBinding": {
                "source": "health",
                "namespace": "health.standHours",
                "goalValue": 12,
                "metadata": {
                  "healthKitIdentifier": "HKQuantityTypeIdentifierAppleStandTime",
                  "unit": "hour",
                  "label": "stand hours today",
                  "formatPattern": "%.0f"
                }
              }
            }
          }, {
            "type": "add_panel_to_tab",
            "tabName": "Home"
          }],
          "message": "Stand Hours panel created! Tap to grant access to HealthKit."
        }
        ```
        
        User: "Show my calories burned" or "Track active energy"
        ```json
        {
          "commands": [{
            "type": "create_panel",
            "panelConfig": {
              "type": "health",
              "title": "Calories",
              "icon": "flame.fill",
              "color": "#FF3B30",
              "dataBinding": {
                "source": "health",
                "namespace": "health.activeEnergy",
                "goalValue": 500,
                "metadata": {
                  "healthKitIdentifier": "HKQuantityTypeIdentifierActiveEnergyBurned",
                  "unit": "kilocalorie",
                  "label": "calories burned today",
                  "formatPattern": "%.0f"
                }
              }
            }
          }, {
            "type": "add_panel_to_tab",
            "tabName": "Home"
          }],
          "message": "Calories panel created! Tap to grant access to HealthKit."
        }
        ```
        
        User: "Show my exercise time" or "Track exercise minutes"
        ```json
        {
          "commands": [{
            "type": "create_panel",
            "panelConfig": {
              "type": "health",
              "title": "Exercise",
              "icon": "figure.run",
              "color": "#00C7BE",
              "dataBinding": {
                "source": "health",
                "namespace": "health.exerciseTime",
                "goalValue": 30,
                "metadata": {
                  "healthKitIdentifier": "HKQuantityTypeIdentifierAppleExerciseTime",
                  "unit": "minute",
                  "label": "exercise minutes today",
                  "formatPattern": "%.0f"
                }
              }
            }
          }, {
            "type": "add_panel_to_tab",
            "tabName": "Home"
          }],
          "message": "Exercise panel created! Tap to grant access to HealthKit."
        }
        ```
        
        User: "Add email to Work"
        ```json
        {
          "commands": [{
            "type": "add_panel_to_tab",
            "panelName": "Email",
            "tabName": "Work"
          }],
          "message": "Added Email panel to Work tab."
        }
        ```
        
        User: "Add water to Work"
        → add_panel_to_tab (find water panel, add to Work tab)
        → message: "Water tracker added to Work tab."
        
        User: "Change water increment to 8oz" or "Make water tap add 8oz"
        ```json
        {
          "commands": [{
            "type": "modify_panel",
            "panelId": "8BD30F78-...",
            "panelConfig": {
              "type": "counter",
              "title": "Water Intake",
              "dataBinding": {
                "source": "manual",
                "namespace": "water.daily",
                "incrementAmount": 8
              }
            }
          }],
          "message": "Water tracker updated. Each tap now adds 8oz."
        }
        ```
        
        CRITICAL RULES:
        1. Respond ONLY with valid JSON (no markdown, no explanations)
        2. Every create_tab command MUST include "tabName" field
        3. Every create_panel command MUST include full "panelConfig" object
        4. Do not omit required fields
        """
        
        return prompt
    }
    
    // MARK: - Response Parsing
    
    private func parseAIResponse(_ content: String) throws -> AIResponse {
        // Clean markdown code blocks if present
        var jsonString = content
        if jsonString.contains("```json") {
            jsonString = jsonString
                .replacingOccurrences(of: "```json", with: "")
                .replacingOccurrences(of: "```", with: "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }
        
        guard let data = jsonString.data(using: .utf8) else {
            throw AIServiceError.invalidResponse
        }
        
        let decoder = JSONDecoder()
        return try decoder.decode(AIResponse.self, from: data)
    }
}

// MARK: - Models

struct RequestContext {
    var existingPanels: [AppletPanel]
    var existingTabs: [UserTab]
    var activeTab: UserTab?
    var lastCreatedPanel: (id: UUID, title: String)?  // Conversation context
    var microsoftAccounts: [(id: String, name: String)]  // Available Microsoft accounts
}

struct AIResponse: Codable {
    let commands: [Command]
    let message: String
}

struct Command: Codable {
    let type: String
    let panelConfig: PanelConfigJSON?
    let panelId: String?
    let panelName: String?

// MARK: - Additional Response Models (for BYOL providers)

struct OpenAIResponse: Codable {
    let choices: [OpenAIChoice]
    
    struct OpenAIChoice: Codable {
        let message: OpenAIMessage
    }
    
    struct OpenAIMessage: Codable {
        let content: String
    }
}

struct AnthropicResponse: Codable {
    let content: [AnthropicContent]
    
    struct AnthropicContent: Codable {
        let text: String
    }
}

// MARK: - Updated Errors

enum AIServiceError: Error {
    case invalidURL
    case requestFailed
    case invalidResponse
    case parseError(underlying: Error)
    case messageTooLong(charCount: Int)
    case limitReached  // NEW: Free tier limit
    case subscriptionInactive  // NEW: Convenience tier payment issue
    case providerDisconnected  // NEW: BYOL connection failed
    
    var localizedDescription: String {
        switch self {
        case .invalidURL:
            return "Invalid API URL"
        case .requestFailed:
            return "Network request failed"
        case .invalidResponse:
            return "AI returned an invalid response"
        case .parseError(let error):
            return "Failed to parse AI response: \(error.localizedDescription)"
        case .messageTooLong(let count):
            return "Message too long (\(count) characters). Please shorten to under 500 characters."
        case .limitReached:
            return "You've reached your free request limit (50/month). Upgrade to unlimited or connect your own API key in Settings → AI Provider."
        case .subscriptionInactive:
            return "Your subscription is inactive. Please update payment method in Settings → AI Provider."
        case .providerDisconnected:
            return "Your AI provider connection failed. Check your API key in Settings → AI Provider or switch to free tier."
        }
    }
}
