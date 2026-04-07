//
//  ProviderSelectionView.swift
//  Tellmi
//
//  Created by Merlin on 2026-04-05.
//  Choose AI provider during onboarding
//

import SwiftUI

struct ProviderSelectionView: View {
    @StateObject private var providerManager = AIProviderManager.shared
    @State private var selectedOption: ProviderOption = .free
    @State private var showingSetup = false
    
    enum ProviderOption: String, CaseIterable {
        case free = "Start Free"
        case chatGPTPlus = "I have ChatGPT Plus"
        case openRouter = "Use OpenRouter"
        
        var icon: String {
            switch self {
            case .free: return "gift.fill"
            case .chatGPTPlus: return "brain.head.profile"
            case .openRouter: return "network"
            }
        }
        
        var description: String {
            switch self {
            case .free: return "50 AI requests/month included"
            case .chatGPTPlus: return "Use your existing $20/mo subscription"
            case .openRouter: return "Most flexible, ~$1-2/month"
            }
        }
        
        var color: Color {
            switch self {
            case .free: return .green
            case .chatGPTPlus: return .blue
            case .openRouter: return .purple
            }
        }
    }
    
    var body: some View {
        VStack(spacing: 32) {
            // Header
            VStack(spacing: 12) {
                Text("Choose Your AI Setup")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                
                Text("You can change this anytime in Settings")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            .padding(.top, 40)
            
            // Options
            VStack(spacing: 16) {
                ForEach(ProviderOption.allCases, id: \.self) { option in
                    ProviderOptionCard(
                        option: option,
                        isSelected: selectedOption == option,
                        onSelect: { selectedOption = option }
                    )
                }
            }
            .padding(.horizontal)
            
            Spacer()
            
            // Continue button
            Button(action: handleContinue) {
                Text("Continue")
                    .font(.headline)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.blue)
                    .cornerRadius(12)
            }
            .padding(.horizontal)
            .padding(.bottom, 32)
        }
        .sheet(isPresented: $showingSetup) {
            setupView
        }
    }
    
    @ViewBuilder
    private var setupView: some View {
        switch selectedOption {
        case .free:
            FreeTierSuccessView()
        case .chatGPTPlus:
            BYOLSetupView(
                provider: .openAI,
                onFallbackToFree: {
                    showingSetup = false
                    providerManager.switchToFreeTier()
                }
            )
        case .openRouter:
            BYOLSetupView(
                provider: .openRouter,
                onFallbackToFree: {
                    showingSetup = false
                    providerManager.switchToFreeTier()
                }
            )
        }
    }
    
    private func handleContinue() {
        if selectedOption == .free {
            // Set up free tier immediately
            providerManager.switchToFreeTier()
        }
        showingSetup = true
    }
}

// MARK: - Provider Option Card

struct ProviderOptionCard: View {
    let option: ProviderSelectionView.ProviderOption
    let isSelected: Bool
    let onSelect: () -> Void
    
    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: 16) {
                // Icon
                Image(systemName: option.icon)
                    .font(.system(size: 32))
                    .foregroundColor(option.color)
                    .frame(width: 50)
                
                // Text
                VStack(alignment: .leading, spacing: 4) {
                    Text(option.rawValue)
                        .font(.headline)
                        .foregroundColor(.primary)
                    
                    Text(option.description)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                // Selection indicator
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundColor(isSelected ? option.color : .gray.opacity(0.3))
            }
            .padding()
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(isSelected ? option.color.opacity(0.1) : Color(.systemGray6))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isSelected ? option.color : Color.clear, lineWidth: 2)
            )
        }
        .buttonStyle(PlainButtonStyle())
    }
}

// MARK: - Preview

struct ProviderSelectionView_Previews: PreviewProvider {
    static var previews: some View {
        ProviderSelectionView()
    }
}
