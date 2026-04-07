//
//  AIProviderState.swift
//  Tellmi
//
//  Created by Merlin on 2026-04-05.
//  BYOL (Bring Your Own LLM) provider state management
//

import Foundation

// MARK: - Provider State

enum AIProviderState: Codable, Equatable {
    case freeTier(requestsUsed: Int, resetDate: Date)
    case convenience(subscriptionId: String, status: SubscriptionStatus)
    case byol(provider: BYOLProvider, apiKey: String, status: ConnectionStatus)
    
    var displayName: String {
        switch self {
        case .freeTier:
            return "Free Tier"
        case .convenience:
            return "Unlimited"
        case .byol(let provider, _, _):
            return provider.rawValue
        }
    }
    
    var isFree: Bool {
        if case .freeTier = self {
            return true
        }
        return false
    }
    
    var isUnlimited: Bool {
        if case .convenience = self {
            return true
        }
        return false
    }
    
    var requestsRemaining: Int? {
        if case .freeTier(let used, _) = self {
            return max(0, 50 - used)
        }
        return nil // Unlimited or BYOL
    }
    
    var resetDate: Date? {
        if case .freeTier(_, let date) = self {
            return date
        }
        return nil
    }
}

// MARK: - BYOL Providers

enum BYOLProvider: String, Codable, CaseIterable {
    case openRouter = "OpenRouter"
    case openAI = "OpenAI (ChatGPT Plus)"
    case anthropic = "Anthropic"
    
    var setupInstructions: String {
        switch self {
        case .openRouter:
            return """
            1. Create account at OpenRouter.ai
            2. Add $5 credits (lasts 3-5 months)
            3. Settings → API Keys → Create
            4. Copy and paste below
            """
        case .openAI:
            return """
            1. Go to platform.openai.com
            2. Settings → API Keys → Create
            3. Copy and paste below
            
            Your ChatGPT Plus includes $5/mo
            API credits - perfect for Tellmi!
            """
        case .anthropic:
            return """
            1. Go to console.anthropic.com
            2. Settings → API Keys → Create
            3. Copy and paste below
            """
        }
    }
    
    var setupURL: URL {
        switch self {
        case .openRouter:
            return URL(string: "https://openrouter.ai")!
        case .openAI:
            return URL(string: "https://platform.openai.com/api-keys")!
        case .anthropic:
            return URL(string: "https://console.anthropic.com")!
        }
    }
    
    var keyPrefix: String {
        switch self {
        case .openRouter:
            return "sk-or-v1-"
        case .openAI:
            return "sk-"
        case .anthropic:
            return "sk-ant-"
        }
    }
    
    var estimatedMonthlyCost: String {
        switch self {
        case .openRouter:
            return "~$1-2/month"
        case .openAI:
            return "~$2-5/month (Plus includes $5 credits)"
        case .anthropic:
            return "~$2-4/month"
        }
    }
}

// MARK: - Connection Status

enum ConnectionStatus: Codable, Equatable {
    case connected
    case testing
    case failed(error: String)
    
    var isConnected: Bool {
        if case .connected = self {
            return true
        }
        return false
    }
    
    var errorMessage: String? {
        if case .failed(let error) = self {
            return error
        }
        return nil
    }
}

// MARK: - Subscription Status

enum SubscriptionStatus: String, Codable {
    case active = "active"
    case pastDue = "past_due"
    case canceled = "canceled"
    case trialing = "trialing"
    
    var isActive: Bool {
        return self == .active || self == .trialing
    }
}

// MARK: - Provider Tier

enum ProviderTier: String, Codable {
    case free = "Free"
    case convenience = "Unlimited ($9/mo)"
    case byol = "Bring Your Own"
    
    var monthlyPrice: Decimal? {
        switch self {
        case .free:
            return 0
        case .convenience:
            return 9.00
        case .byol:
            return nil // User pays provider directly
        }
    }
    
    var description: String {
        switch self {
        case .free:
            return "50 AI requests/month included"
        case .convenience:
            return "Unlimited requests, no setup required"
        case .byol:
            return "Use your own API key, pay provider directly"
        }
    }
}
