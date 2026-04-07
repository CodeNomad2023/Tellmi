//
//  AIProviderHelpView.swift
//  Tellmi
//
//  Created by Merlin on 2026-04-05.
//  Help documentation for AI providers
//

import SwiftUI

struct AIProviderHelpView: View {
    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Tellmi uses AI to understand your requests and build your workspace.")
                        .font(.body)
                    
                    Text("You have three options:")
                        .font(.body)
                        .fontWeight(.medium)
                        .padding(.top, 8)
                }
                .padding(.vertical, 8)
            }
            
            Section(header: Text("Free Tier")) {
                VStack(alignment: .leading, spacing: 8) {
                    Label("50 requests/month included", systemImage: "gift.fill")
                        .foregroundColor(.green)
                    
                    Text("Perfect for:")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .padding(.top, 4)
                    
                    Text("• Trying Tellmi\n• Light usage\n• Getting started")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .padding(.vertical, 8)
            }
            
            Section(header: Text("Unlimited ($9/mo)")) {
                VStack(alignment: .leading, spacing: 8) {
                    Label("Unlimited requests", systemImage: "infinity.circle.fill")
                        .foregroundColor(.blue)
                    
                    Text("Perfect for:")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .padding(.top, 4)
                    
                    Text("• Daily use\n• No setup hassle\n• Best quality (Claude Sonnet)\n• Predictable pricing")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .padding(.vertical, 8)
            }
            
            Section(header: Text("Bring Your Own")) {
                VStack(alignment: .leading, spacing: 8) {
                    Label("Use your own API key", systemImage: "key.fill")
                        .foregroundColor(.purple)
                    
                    Text("Perfect for:")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .padding(.top, 4)
                    
                    Text("• Already have ChatGPT Plus\n• Cost-conscious power users\n• Prefer specific models")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    Text("Typical cost: $1-5/month depending on usage")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .padding(.top, 4)
                }
                .padding(.vertical, 8)
            }
            
            Section(header: Text("Comparison")) {
                VStack(spacing: 0) {
                    ComparisonRow(
                        feature: "Setup Time",
                        free: "Instant",
                        unlimited: "Instant",
                        byol: "5 minutes"
                    )
                    
                    Divider()
                    
                    ComparisonRow(
                        feature: "Monthly Cost",
                        free: "$0",
                        unlimited: "$9",
                        byol: "$1-5"
                    )
                    
                    Divider()
                    
                    ComparisonRow(
                        feature: "Request Limit",
                        free: "50/month",
                        unlimited: "Unlimited",
                        byol: "Unlimited"
                    )
                    
                    Divider()
                    
                    ComparisonRow(
                        feature: "AI Quality",
                        free: "Good",
                        unlimited: "Best",
                        byol: "Varies"
                    )
                }
            }
            
            Section(header: Text("Frequently Asked Questions")) {
                DisclosureGroup("What happens if I hit the free limit?") {
                    Text("You can upgrade to Unlimited ($9/mo) or connect your own API key. Your workspace data is safe - you just can't make new AI requests until next month or you upgrade.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .padding(.vertical, 8)
                }
                
                DisclosureGroup("Can I switch providers anytime?") {
                    Text("Yes! Go to Settings → AI Provider → Change Provider. Your workspace data stays intact when you switch.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .padding(.vertical, 8)
                }
                
                DisclosureGroup("Is my API key secure?") {
                    Text("Yes. API keys are stored in your iPhone's Keychain (the same secure storage used for passwords) and are never sent to Tellmi's servers.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .padding(.vertical, 8)
                }
                
                DisclosureGroup("What if my ChatGPT Plus expires?") {
                    Text("If your API key stops working, Tellmi will alert you and offer to switch to the free tier so you can keep using the app.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .padding(.vertical, 8)
                }
            }
        }
        .navigationTitle("How It Works")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct ComparisonRow: View {
    let feature: String
    let free: String
    let unlimited: String
    let byol: String
    
    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Text(feature)
                    .font(.caption)
                    .fontWeight(.medium)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal)
            .padding(.top, 8)
            
            HStack(spacing: 0) {
                tierValue(free, color: .green)
                tierValue(unlimited, color: .blue)
                tierValue(byol, color: .purple)
            }
            .padding(.horizontal)
            .padding(.bottom, 8)
        }
    }
    
    private func tierValue(_ value: String, color: Color) -> some View {
        Text(value)
            .font(.caption2)
            .foregroundColor(color)
            .frame(maxWidth: .infinity)
    }
}

struct AIProviderHelpView_Previews: PreviewProvider {
    static var previews: some View {
        NavigationView {
            AIProviderHelpView()
        }
    }
}
