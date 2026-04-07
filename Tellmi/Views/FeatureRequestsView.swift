//
//  FeatureRequestsView.swift
//  Tellmi
//
//  Shows user's feature requests and their status.
//

import SwiftUI

struct FeatureRequestsView: View {
    @State private var requests: [FeatureRequest] = []
    @State private var isLoading = true
    @State private var errorMessage: String?
    
    var body: some View {
        List {
            if isLoading {
                Section {
                    HStack {
                        Spacer()
                        ProgressView()
                        Spacer()
                    }
                }
            } else if let error = errorMessage {
                Section {
                    Text(error)
                        .foregroundColor(.secondary)
                        .font(.caption)
                }
            } else if requests.isEmpty {
                Section {
                    VStack(spacing: 12) {
                        Image(systemName: "lightbulb")
                            .font(.system(size: 48))
                            .foregroundColor(.orange)
                        
                        Text("No feature requests yet")
                            .font(.headline)
                        
                        Text("When you ask for something Tellmi doesn't support yet, it'll appear here.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding()
                }
            } else {
                Section {
                    ForEach(requests) { request in
                        FeatureRequestRow(request: request)
                    }
                } header: {
                    Text("Your Requests")
                } footer: {
                    Text("Tellmi will notify you when these features are ready.")
                }
            }
        }
        .navigationTitle("Feature Requests")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await loadRequests()
        }
        .refreshable {
            await loadRequests()
        }
    }
    
    private func loadRequests() async {
        isLoading = true
        errorMessage = nil
        
        do {
            requests = try await FirebaseService.shared.getUserRequests()
            isLoading = false
        } catch {
            errorMessage = "Failed to load requests: \(error.localizedDescription)"
            isLoading = false
        }
    }
}

struct FeatureRequestRow: View {
    let request: FeatureRequest
    @State private var demandCount: Int?
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                // Category icon
                Image(systemName: categoryIcon)
                    .foregroundColor(categoryColor)
                
                // Feature name
                Text(featureName)
                    .font(.headline)
                
                Spacer()
                
                // Status badge
                if request.notified {
                    Text("Ready!")
                        .font(.caption)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.green.opacity(0.2))
                        .foregroundColor(.green)
                        .cornerRadius(8)
                } else {
                    Text("Requested")
                        .font(.caption)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.orange.opacity(0.2))
                        .foregroundColor(.orange)
                        .cornerRadius(8)
                }
            }
            
            // User's message
            Text(request.message)
                .font(.caption)
                .foregroundColor(.secondary)
                .lineLimit(2)
            
            // Demand count and timestamp
            HStack {
                if let count = demandCount, count > 1 {
                    Label("\(count) users want this", systemImage: "person.2.fill")
                        .font(.caption2)
                        .foregroundColor(.blue)
                }
                
                Spacer()
                
                Text(formatDate(request.timestamp))
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 4)
        .task {
            await loadDemandCount()
        }
    }
    
    private var categoryIcon: String {
        switch request.category {
        case "integration": return "link.circle.fill"
        case "panel_type": return "square.grid.2x2"
        case "action": return "bolt.fill"
        default: return "lightbulb.fill"
        }
    }
    
    private var categoryColor: Color {
        switch request.category {
        case "integration": return .blue
        case "panel_type": return .purple
        case "action": return .orange
        default: return .gray
        }
    }
    
    private var featureName: String {
        // Convert snake_case to Title Case
        request.feature
            .replacingOccurrences(of: "_", with: " ")
            .capitalized
    }
    
    private func formatDate(_ date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .short
        return formatter.localizedString(for: date, relativeTo: Date())
    }
    
    private func loadDemandCount() async {
        do {
            demandCount = try await FirebaseService.shared.getFeatureRequestCount(feature: request.feature)
        } catch {
            print("Failed to load demand count: \(error)")
        }
    }
}

#Preview {
    NavigationView {
        FeatureRequestsView()
    }
}
