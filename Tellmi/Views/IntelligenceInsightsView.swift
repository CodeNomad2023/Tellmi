//
//  IntelligenceInsightsView.swift
//  Tellmi
//
//  Displays proactive insights from intelligence engine.
//  Shows conflicts, trends, correlations, predictions.
//

import SwiftUI

struct IntelligenceInsightsView: View {
    @StateObject private var intelligence = IntelligenceEngine.shared
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    // Learning Stats Summary
                    learningStatsCard
                    
                    if intelligence.activeInsights.isEmpty {
                        emptyState
                    } else {
                        ForEach(intelligence.activeInsights) { insight in
                            InsightCard(insight: insight)
                        }
                    }
                }
                .padding()
                .padding(.bottom, 80)  // Extra padding at bottom to clear tab bar
            }
            .navigationTitle("Intelligence")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button(action: refreshInsights) {
                            Label("Refresh", systemImage: "arrow.clockwise")
                        }
                        
                        #if DEBUG
                        Button(action: createDemoInsight) {
                            Label("Create Demo Insight", systemImage: "wand.and.stars")
                        }
                        #endif
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
            }
        }
    }
    
    private var learningStatsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Intelligence Status")
                .font(.headline)
            
            HStack(spacing: 20) {
                StatBubble(
                    icon: "brain.head.profile",
                    value: "\(intelligence.detectedTrends.count)",
                    label: "Trends"
                )
                
                StatBubble(
                    icon: "chart.xyaxis.line",
                    value: "\(intelligence.dataSourceCount)",
                    label: "Data Sources"
                )
                
                StatBubble(
                    icon: "checkmark.circle",
                    value: "\(intelligence.acceptedInsightCount)",
                    label: "Accepted"
                )
                
                StatBubble(
                    icon: "clock.arrow.circlepath",
                    value: "\(intelligence.activeInsights.count)",
                    label: "Active"
                )
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(.secondarySystemBackground))
        )
    }
    
    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "brain.head.profile")
                .font(.system(size: 60))
                .foregroundColor(.secondary)
            
            Text("No Insights Yet")
                .font(.title2)
                .fontWeight(.semibold)
            
            Text("The intelligence engine is learning your patterns. Check back soon for proactive suggestions.")
                .font(.body)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 60)
    }
    
    private func refreshInsights() {
        // Trigger manual refresh
        print("🧠 Manual refresh requested")
    }
    
    #if DEBUG
    private func createDemoInsight() {
        let demoInsight = IntelligenceInsight(
            id: UUID(),
            type: .conflict,
            title: "Demo: Schedule Conflict",
            message: "Your 2pm meeting conflicts with meal prep scheduled for 1:30-3pm. This is a test insight to demonstrate the intelligence system.",
            confidence: 0.95,
            actionable: true,
            suggestedActions: [
                "Reschedule meal prep to 5pm",
                "Move meeting to 3pm",
                "Order takeout instead"
            ],
            relatedApplets: ["calendar", "mealplan"],
            timestamp: Date()
        )
        
        intelligence.activeInsights.append(demoInsight)
        print("🧠 Demo insight created")
    }
    #endif
}

struct InsightCard: View {
    let insight: IntelligenceInsight
    @State private var isExpanded = false
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header
            HStack(alignment: .top) {
                insightIcon
                    .font(.title2)
                    .foregroundColor(insightColor)
                
                VStack(alignment: .leading, spacing: 4) {
                    Text(insight.title)
                        .font(.headline)
                    
                    Text(insight.message)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .lineLimit(isExpanded ? nil : 2)
                }
                
                Spacer()
                
                Text("\(Int(insight.confidence * 100))%")
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(insightColor)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(insightColor.opacity(0.1))
                    .cornerRadius(8)
            }
            
            // Suggested Actions
            if insight.actionable && !insight.suggestedActions.isEmpty {
                Divider()
                
                VStack(alignment: .leading, spacing: 8) {
                    Text("Suggested Actions")
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundColor(.secondary)
                    
                    ForEach(insight.suggestedActions, id: \.self) { action in
                        Button(action: {
                            handleAction(action)
                        }) {
                            HStack {
                                Image(systemName: "checkmark.circle")
                                Text(action)
                                    .font(.subheadline)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            .padding(.vertical, 8)
                            .padding(.horizontal, 12)
                            .background(Color(.systemGray6))
                            .cornerRadius(8)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            
            // Footer Actions
            HStack(spacing: 12) {
                Button(action: { dismissInsight() }) {
                    Label("Dismiss", systemImage: "xmark.circle")
                        .font(.caption)
                }
                .buttonStyle(.borderless)
                .foregroundColor(.secondary)
                
                Button(action: { snoozeInsight() }) {
                    Label("Remind Later", systemImage: "clock")
                        .font(.caption)
                }
                .buttonStyle(.borderless)
                .foregroundColor(.secondary)
                
                Spacer()
                
                ForEach(insight.relatedApplets, id: \.self) { applet in
                    Text(applet.capitalized)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(Color(.systemGray5))
                        .cornerRadius(4)
                }
                
                Text(insight.timestamp, style: .relative)
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(.systemBackground))
                .shadow(color: Color.black.opacity(0.05), radius: 8, x: 0, y: 2)
        )
        .onTapGesture {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                isExpanded.toggle()
            }
        }
    }
    
    private var insightIcon: some View {
        Group {
            switch insight.type {
            case .conflict:
                Image(systemName: "exclamationmark.triangle.fill")
            case .trend:
                Image(systemName: "chart.line.uptrend.xyaxis")
            case .correlation:
                Image(systemName: "link.circle.fill")
            case .prediction:
                Image(systemName: "crystal.ball.fill")
            case .orchestration:
                Image(systemName: "wand.and.stars")
            }
        }
    }
    
    private var insightColor: Color {
        switch insight.type {
        case .conflict:
            return .orange
        case .trend:
            return .blue
        case .correlation:
            return .purple
        case .prediction:
            return .green
        case .orchestration:
            return .pink
        }
    }
    
    private func handleAction(_ action: String) {
        print("🧠 User selected action: \(action)")
        IntelligenceEngine.shared.recordUserResponse(
            insightId: insight.id,
            action: .accepted
        )
        
        // Remove insight from active list
        withAnimation {
            IntelligenceEngine.shared.activeInsights.removeAll { $0.id == insight.id }
        }
        
        // TODO: Execute the selected action
        // - Update calendar
        // - Modify meal plan
        // - Create reminders
        // etc.
    }
    
    private func dismissInsight() {
        print("🧠 User dismissed insight: \(insight.id)")
        IntelligenceEngine.shared.recordUserResponse(
            insightId: insight.id,
            action: .dismissed
        )
        
        withAnimation {
            IntelligenceEngine.shared.activeInsights.removeAll { $0.id == insight.id }
        }
    }
    
    private func snoozeInsight() {
        print("🧠 User snoozed insight: \(insight.id)")
        IntelligenceEngine.shared.recordUserResponse(
            insightId: insight.id,
            action: .snoozed
        )
        
        withAnimation {
            IntelligenceEngine.shared.activeInsights.removeAll { $0.id == insight.id }
        }
        
        // TODO: Re-surface insight after snooze period (e.g., 1 hour, 1 day)
    }
}

struct StatBubble: View {
    let icon: String
    let value: String
    let label: String
    
    var body: some View {
        VStack(spacing: 4) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundColor(.blue)
            Text(value)
                .font(.title3)
                .fontWeight(.semibold)
            Text(label)
                .font(.caption2)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

#Preview {
    IntelligenceInsightsView()
}
