//
//  MyFeatureRequestsView.swift
//  Tellmi
//
//  Shows user's requested features and their status
//

import SwiftUI

struct MyFeatureRequestsView: View {
    @StateObject private var manager = FeatureRequestManager.shared
    
    var body: some View {
        List {
            if manager.requests.isEmpty {
                emptyState
            } else {
                ForEach(manager.requests.filter { $0.status != .dismissed }) { request in
                    RequestRow(request: request)
                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                            Button(role: .destructive) {
                                manager.dismissRequest(request.id)
                            } label: {
                                Label("Dismiss", systemImage: "xmark.circle")
                            }
                        }
                }
            }
        }
        .navigationTitle("My Feature Requests")
        .navigationBarTitleDisplayMode(.inline)
    }
    
    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "star.circle")
                .font(.system(size: 60))
                .foregroundColor(.secondary)
            
            Text("No Feature Requests")
                .font(.title2)
                .fontWeight(.semibold)
            
            Text("When you ask for features that don't exist yet, I'll track them here and notify you when they're ready.")
                .font(.body)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets())
    }
}

struct RequestRow: View {
    let request: UserFeatureRequest
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(request.featureName)
                    .font(.headline)
                
                Spacer()
                
                StatusBadge(status: request.status)
            }
            
            Text(request.userPrompt)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .lineLimit(2)
            
            HStack(spacing: 12) {
                Label(request.displayTimestamp, systemImage: "clock")
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                if let availableSince = request.availableSince {
                    Label("Available!", systemImage: "checkmark.circle.fill")
                        .font(.caption)
                        .foregroundColor(.green)
                }
            }
        }
        .padding(.vertical, 4)
    }
}

struct StatusBadge: View {
    let status: UserFeatureRequest.RequestStatus
    
    var body: some View {
        Text(status.rawValue)
            .font(.caption)
            .fontWeight(.medium)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(backgroundColor)
            .foregroundColor(textColor)
            .cornerRadius(8)
    }
    
    private var backgroundColor: Color {
        switch status {
        case .pending:
            return Color.orange.opacity(0.2)
        case .inProgress:
            return Color.blue.opacity(0.2)
        case .available:
            return Color.green.opacity(0.2)
        case .dismissed:
            return Color.gray.opacity(0.2)
        }
    }
    
    private var textColor: Color {
        switch status {
        case .pending:
            return .orange
        case .inProgress:
            return .blue
        case .available:
            return .green
        case .dismissed:
            return .gray
        }
    }
}

#Preview {
    NavigationView {
        MyFeatureRequestsView()
    }
}
