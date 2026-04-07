//
//  ConvenienceTierUpgradeView.swift
//  Tellmi
//
//  Created by Merlin on 2026-04-05.
//  Upgrade to Convenience tier ($9/mo)
//

import SwiftUI

struct ConvenienceTierUpgradeView: View {
    @StateObject private var providerManager = AIProviderManager.shared
    @Environment(\.dismiss) private var dismiss
    @State private var isProcessing = false
    
    var body: some View {
        NavigationView {
            VStack(spacing: 32) {
                // Header
                VStack(spacing: 16) {
                    ZStack {
                        Circle()
                            .fill(Color.blue.opacity(0.2))
                            .frame(width: 100, height: 100)
                        
                        Image(systemName: "infinity.circle.fill")
                            .font(.system(size: 60))
                            .foregroundColor(.blue)
                    }
                    
                    Text("Upgrade to Unlimited")
                        .font(.largeTitle)
                        .fontWeight(.bold)
                    
                    Text("Never worry about request limits")
                        .font(.title3)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.top, 40)
                
                // Features
                VStack(spacing: 16) {
                    FeatureBenefit(
                        icon: "infinity",
                        title: "Unlimited AI Requests",
                        description: "Use Tellmi as much as you want"
                    )
                    
                    FeatureBenefit(
                        icon: "bolt.fill",
                        title: "Claude Sonnet 3.5",
                        description: "Best quality responses"
                    )
                    
                    FeatureBenefit(
                        icon: "checkmark.shield.fill",
                        title: "No Setup Required",
                        description: "Works immediately, no API keys"
                    )
                    
                    FeatureBenefit(
                        icon: "dollarsign.circle.fill",
                        title: "Transparent Pricing",
                        description: "$9/month, cancel anytime"
                    )
                }
                .padding()
                .background(Color(.systemGray6))
                .cornerRadius(16)
                .padding(.horizontal)
                
                Spacer()
                
                // Pricing
                VStack(spacing: 8) {
                    Text("$9.00")
                        .font(.system(size: 48, weight: .bold))
                    
                    Text("per month")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                
                // Subscribe button
                Button(action: handleUpgrade) {
                    HStack {
                        if isProcessing {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle(tint: .white))
                            Text("Processing...")
                        } else {
                            Text("Subscribe Now")
                        }
                    }
                    .font(.headline)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.blue)
                    .cornerRadius(12)
                }
                .disabled(isProcessing)
                .padding(.horizontal)
                
                Text("Cancel anytime in Settings")
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                .padding(.bottom, 32)
            }
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarItems(trailing: Button("Cancel") { dismiss() })
        }
    }
    
    private func handleUpgrade() {
        isProcessing = true
        
        // TODO: Integrate with Stripe
        // For now, simulate upgrade
        Task {
            try? await Task.sleep(nanoseconds: 2_000_000_000) // 2 seconds
            
            providerManager.switchToConvenience(subscriptionId: "sub_mock_\(UUID().uuidString)")
            
            await MainActor.run {
                isProcessing = false
                dismiss()
            }
        }
    }
}

struct FeatureBenefit: View {
    let icon: String
    let title: String
    let description: String
    
    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundColor(.blue)
                .frame(width: 40)
            
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline)
                
                Text(description)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
        }
        .padding(.horizontal)
    }
}

struct ConvenienceTierUpgradeView_Previews: PreviewProvider {
    static var previews: some View {
        ConvenienceTierUpgradeView()
    }
}
