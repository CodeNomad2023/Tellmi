//
//  AIProviderSettingsView.swift
//  Tellmi
//
//  Created by Merlin on 2026-04-05.
//  AI provider management in Settings
//

import SwiftUI

struct AIProviderSettingsView: View {
    @StateObject private var providerManager = AIProviderManager.shared
    @State private var showingChangeProvider = false
    @State private var showingUpgrade = false
    
    var body: some View {
        List {
            // Current Provider Section
            Section {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Current Provider")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        
                        Text(providerManager.currentState.displayName)
                            .font(.headline)
                    }
                    
                    Spacer()
                    
                    statusBadge
                }
                
                // Usage stats (free tier only)
                if case .freeTier(let used, let resetDate) = providerManager.currentState {
                    VStack(spacing: 12) {
                        // Progress bar
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text("\(used) of 50 requests used")
                                    .font(.subheadline)
                                Spacer()
                                Text("\(50 - used) remaining")
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                            }
                            
                            ProgressView(value: Double(used), total: 50)
                                .tint(used >= 45 ? .orange : .blue)
                        }
                        
                        // Reset date
                        HStack {
                            Image(systemName: "calendar")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            
                            Text("Resets \(resetDate, style: .relative)")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding(.vertical, 8)
                }
                
                // Subscription info (convenience tier)
                if case .convenience(_, let status) = providerManager.currentState {
                    HStack {
                        Image(systemName: "infinity.circle.fill")
                            .foregroundColor(.blue)
                        
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Unlimited Requests")
                                .font(.subheadline)
                            
                            Text("$9.00/month • \(status.rawValue)")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        
                        Spacer()
                    }
                }
                
                // BYOL info
                if case .byol(let provider, _, let status) = providerManager.currentState {
                    HStack {
                        Image(systemName: status.isConnected ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                            .foregroundColor(status.isConnected ? .green : .orange)
                        
                        VStack(alignment: .leading, spacing: 4) {
                            Text(provider.rawValue)
                                .font(.subheadline)
                            
                            Text(status.isConnected ? "Connected" : (status.errorMessage ?? "Connection issue"))
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        
                        Spacer()
                    }
                }
            } header: {
                Text("AI Provider")
            }
            
            // Actions
            Section {
                Button(action: { showingChangeProvider = true }) {
                    Label("Change Provider", systemImage: "arrow.triangle.2.circlepath")
                }
                
                // Show upgrade button for free tier
                if providerManager.currentState.isFree {
                    Button(action: { showingUpgrade = true }) {
                        Label("Upgrade to Unlimited ($9/mo)", systemImage: "arrow.up.circle.fill")
                            .foregroundColor(.blue)
                    }
                }
            }
            
            // Help & Info
            Section {
                NavigationLink(destination: AIProviderHelpView()) {
                    Label("How It Works", systemImage: "questionmark.circle")
                }
                
                NavigationLink(destination: UsageEstimatorView()) {
                    Label("Estimate Your Usage", systemImage: "chart.bar")
                }
            } header: {
                Text("Help & Information")
            }
        }
        .navigationTitle("AI Provider")
        .sheet(isPresented: $showingChangeProvider) {
            ProviderSelectionView()
        }
        .sheet(isPresented: $showingUpgrade) {
            ConvenienceTierUpgradeView()
        }
    }
    
    @ViewBuilder
    private var statusBadge: some View {
        if providerManager.currentState.isFree {
            if providerManager.requestLimitReached() {
                Text("Limit Reached")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.orange.opacity(0.2))
                    .foregroundColor(.orange)
                    .cornerRadius(6)
            } else {
                Text("Active")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.green.opacity(0.2))
                    .foregroundColor(.green)
                    .cornerRadius(6)
            }
        } else if case .byol(_, _, let status) = providerManager.currentState {
            Text(status.isConnected ? "Connected" : "Error")
                .font(.caption)
                .fontWeight(.semibold)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(status.isConnected ? Color.green.opacity(0.2) : Color.orange.opacity(0.2))
                .foregroundColor(status.isConnected ? .green : .orange)
                .cornerRadius(6)
        } else {
            Text("Active")
                .font(.caption)
                .fontWeight(.semibold)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.green.opacity(0.2))
                .foregroundColor(.green)
                .cornerRadius(6)
        }
    }
}

struct AIProviderSettingsView_Previews: PreviewProvider {
    static var previews: some View {
        NavigationView {
            AIProviderSettingsView()
        }
    }
}
