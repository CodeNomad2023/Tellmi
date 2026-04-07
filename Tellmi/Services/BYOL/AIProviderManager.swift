//
//  AIProviderManager.swift
//  Tellmi
//
//  Created by Merlin on 2026-04-05.
//  Manages AI provider state, switching, and request tracking
//

import Foundation
import Combine

@MainActor
class AIProviderManager: ObservableObject {
    static let shared = AIProviderManager()
    
    @Published private(set) var currentState: AIProviderState
    @Published private(set) var isTestingConnection = false
    
    private let userDefaults = UserDefaults.standard
    private let keychain = AIKeychainManager.shared
    
    private let stateKey = "ai_provider_state"
    private let requestCountKey = "ai_request_count"
    private let resetDateKey = "ai_reset_date"
    
    private init() {
        // Load saved state or default to free tier
        if let data = userDefaults.data(forKey: stateKey),
           let state = try? JSONDecoder().decode(AIProviderState.self, from: data) {
            self.currentState = state
        } else {
            // Initialize with free tier (50 requests, resets in 30 days)
            let resetDate = Calendar.current.date(byAdding: .day, value: 30, to: Date())!
            self.currentState = .freeTier(requestsUsed: 0, resetDate: resetDate)
            saveState()
        }
        
        // Check if free tier needs reset
        checkAndResetFreeTier()
    }
    
    // MARK: - State Management
    
    func switchToFreeTier() {
        let resetDate = Calendar.current.date(byAdding: .day, value: 30, to: Date())!
        currentState = .freeTier(requestsUsed: 0, resetDate: resetDate)
        saveState()
        print("✅ Switched to Free Tier")
    }
    
    func switchToConvenience(subscriptionId: String) {
        currentState = .convenience(subscriptionId: subscriptionId, status: .active)
        saveState()
        print("✅ Switched to Convenience Tier ($9/mo)")
    }
    
    func switchToBYOL(provider: BYOLProvider, apiKey: String) async -> Bool {
        // Test connection first
        currentState = .byol(provider: provider, apiKey: apiKey, status: .testing)
        isTestingConnection = true
        
        let success = await testConnection(provider: provider, apiKey: apiKey)
        
        if success {
            currentState = .byol(provider: provider, apiKey: apiKey, status: .connected)
            keychain.saveAPIKey(apiKey, for: provider.rawValue)
            saveState()
            print("✅ Connected to \(provider.rawValue)")
        } else {
            currentState = .byol(provider: provider, apiKey: apiKey, status: .failed(error: "Connection failed. Check your API key."))
            print("❌ Failed to connect to \(provider.rawValue)")
        }
        
        isTestingConnection = false
        return success
    }
    
    func updateSubscriptionStatus(_ status: SubscriptionStatus) {
        if case .convenience(let id, _) = currentState {
            currentState = .convenience(subscriptionId: id, status: status)
            saveState()
        }
    }
    
    // MARK: - Request Tracking (Free Tier Only)
    
    func incrementRequestCount() -> Bool {
        guard case .freeTier(let used, let resetDate) = currentState else {
            return true // Unlimited or BYOL, always allow
        }
        
        if used >= 50 {
            print("⚠️ Free tier limit reached (50/50)")
            return false // Limit reached
        }
        
        currentState = .freeTier(requestsUsed: used + 1, resetDate: resetDate)
        saveState()
        print("📊 Free tier: \(used + 1)/50 requests used")
        return true
    }
    
    func checkAndResetFreeTier() {
        guard case .freeTier(_, let resetDate) = currentState else {
            return
        }
        
        if Date() >= resetDate {
            // Reset to new 30-day period
            let newResetDate = Calendar.current.date(byAdding: .day, value: 30, to: Date())!
            currentState = .freeTier(requestsUsed: 0, resetDate: newResetDate)
            saveState()
            print("🔄 Free tier reset: 0/50 requests")
        }
    }
    
    // MARK: - Connection Testing
    
    private func testConnection(provider: BYOLProvider, apiKey: String) async -> Bool {
        // Simple test: Try to make a minimal API call
        do {
            switch provider {
            case .openRouter:
                return await testOpenRouter(apiKey: apiKey)
            case .openAI:
                return await testOpenAI(apiKey: apiKey)
            case .anthropic:
                return await testAnthropic(apiKey: apiKey)
            }
        } catch {
            print("❌ Connection test error: \(error)")
            return false
        }
    }
    
    private func testOpenRouter(apiKey: String) async -> Bool {
        guard let url = URL(string: "https://openrouter.ai/api/v1/models") else { return false }
        
        var request = URLRequest(url: url)
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        
        do {
            let (_, response) = try await URLSession.shared.data(for: request)
            return (response as? HTTPURLResponse)?.statusCode == 200
        } catch {
            return false
        }
    }
    
    private func testOpenAI(apiKey: String) async -> Bool {
        guard let url = URL(string: "https://api.openai.com/v1/models") else { return false }
        
        var request = URLRequest(url: url)
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        
        do {
            let (_, response) = try await URLSession.shared.data(for: request)
            return (response as? HTTPURLResponse)?.statusCode == 200
        } catch {
            return false
        }
    }
    
    private func testAnthropic(apiKey: String) async -> Bool {
        // Anthropic doesn't have a simple /models endpoint
        // We'll do a minimal message call with max_tokens: 1
        guard let url = URL(string: "https://api.anthropic.com/v1/messages") else { return false }
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let body: [String: Any] = [
            "model": "claude-3-haiku-20240307",
            "max_tokens": 1,
            "messages": [["role": "user", "content": "Hi"]]
        ]
        
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        
        do {
            let (_, response) = try await URLSession.shared.data(for: request)
            return (response as? HTTPURLResponse)?.statusCode == 200
        } catch {
            return false
        }
    }
    
    // MARK: - Persistence
    
    private func saveState() {
        if let data = try? JSONEncoder().encode(currentState) {
            userDefaults.set(data, forKey: stateKey)
        }
    }
    
    // MARK: - Helpers
    
    func canMakeRequest() -> Bool {
        switch currentState {
        case .freeTier(let used, _):
            return used < 50
        case .convenience(_, let status):
            return status.isActive
        case .byol(_, _, let status):
            return status.isConnected
        }
    }
    
    func requestLimitReached() -> Bool {
        if case .freeTier(let used, _) = currentState {
            return used >= 50
        }
        return false
    }
}
