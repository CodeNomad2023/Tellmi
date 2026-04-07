//
//  UsageEstimatorView.swift
//  Tellmi
//
//  Created by Merlin on 2026-04-05.
//  Help users estimate their monthly AI usage
//

import SwiftUI

struct UsageEstimatorView: View {
    @State private var panelsCreated = 10
    @State private var modificationsPerDay = 5
    @State private var scheduledContent = false
    
    private var estimatedRequests: Int {
        let panelCreation = panelsCreated
        let dailyMods = modificationsPerDay * 30
        let scheduled = scheduledContent ? 30 : 0 // 1 per day
        return panelCreation + dailyMods + scheduled
    }
    
    private var recommendation: ProviderRecommendation {
        if estimatedRequests <= 50 {
            return .free
        } else if estimatedRequests <= 200 {
            return .unlimited
        } else {
            return .byol
        }
    }
    
    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Answer a few questions to see which option fits your usage.")
                        .font(.body)
                        .padding(.bottom, 8)
                }
            }
            
            Section(header: Text("Your Usage")) {
                VStack(alignment: .leading, spacing: 16) {
                    // Panels created per month
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Panels you'll create per month")
                                .font(.subheadline)
                            Spacer()
                            Text("\(panelsCreated)")
                                .font(.headline)
                                .foregroundColor(.blue)
                        }
                        
                        Slider(value: Binding(
                            get: { Double(panelsCreated) },
                            set: { panelsCreated = Int($0) }
                        ), in: 0...50, step: 5)
                    }
                    
                    Divider()
                    
                    // Modifications per day
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Changes/updates per day")
                                .font(.subheadline)
                            Spacer()
                            Text("\(modificationsPerDay)")
                                .font(.headline)
                                .foregroundColor(.blue)
                        }
                        
                        Slider(value: Binding(
                            get: { Double(modificationsPerDay) },
                            set: { modificationsPerDay = Int($0) }
                        ), in: 0...20, step: 1)
                    }
                    
                    Divider()
                    
                    // Scheduled content
                    Toggle(isOn: $scheduledContent) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Scheduled AI content")
                                .font(.subheadline)
                            Text("Daily quotes, meal plans, etc.")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                }
                .padding(.vertical, 8)
            }
            
            Section(header: Text("Your Estimate")) {
                VStack(spacing: 16) {
                    // Total requests
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Estimated Monthly Requests")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            
                            Text("\(estimatedRequests)")
                                .font(.system(size: 36, weight: .bold))
                                .foregroundColor(.blue)
                        }
                        
                        Spacer()
                    }
                    
                    // Breakdown
                    VStack(alignment: .leading, spacing: 8) {
                        BreakdownRow(label: "Panel creation", value: panelsCreated)
                        BreakdownRow(label: "Daily modifications", value: modificationsPerDay * 30)
                        if scheduledContent {
                            BreakdownRow(label: "Scheduled content", value: 30)
                        }
                    }
                    .padding()
                    .background(Color(.systemGray6))
                    .cornerRadius(12)
                }
                .padding(.vertical, 8)
            }
            
            Section(header: Text("Recommended Option")) {
                recommendationCard
            }
        }
        .navigationTitle("Estimate Usage")
        .navigationBarTitleDisplayMode(.inline)
    }
    
    @ViewBuilder
    private var recommendationCard: some View {
        switch recommendation {
        case .free:
            RecommendationCard(
                icon: "gift.fill",
                color: .green,
                title: "Free Tier",
                description: "Your estimated usage (\(estimatedRequests) requests) fits within the free tier (50 requests/month).",
                pricing: "$0/month"
            )
            
        case .unlimited:
            RecommendationCard(
                icon: "infinity.circle.fill",
                color: .blue,
                title: "Unlimited",
                description: "Your estimated usage (\(estimatedRequests) requests) exceeds the free tier. Unlimited gives you worry-free access.",
                pricing: "$9/month"
            )
            
        case .byol:
            RecommendationCard(
                icon: "key.fill",
                color: .purple,
                title: "Bring Your Own",
                description: "With heavy usage (\(estimatedRequests) requests), bringing your own API key may be more cost-effective.",
                pricing: "~$2-5/month"
            )
        }
    }
}

enum ProviderRecommendation {
    case free
    case unlimited
    case byol
}

struct BreakdownRow: View {
    let label: String
    let value: Int
    
    var body: some View {
        HStack {
            Text(label)
                .font(.caption)
                .foregroundColor(.secondary)
            
            Spacer()
            
            Text("\(value)")
                .font(.caption)
                .fontWeight(.medium)
        }
    }
}

struct RecommendationCard: View {
    let icon: String
    let color: Color
    let title: String
    let description: String
    let pricing: String
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 16) {
                Image(systemName: icon)
                    .font(.system(size: 40))
                    .foregroundColor(color)
                
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.title3)
                        .fontWeight(.bold)
                    
                    Text(pricing)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
            }
            
            Text(description)
                .font(.body)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding()
        .background(color.opacity(0.1))
        .cornerRadius(12)
    }
}

struct UsageEstimatorView_Previews: PreviewProvider {
    static var previews: some View {
        NavigationView {
            UsageEstimatorView()
        }
    }
}
