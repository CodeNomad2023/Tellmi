//
//  TabBarView.swift
//  Tellmi
//
//  Bottom tab bar with user-created tabs.
//

import SwiftUI

struct TabBarView: View {
    @ObservedObject var tabManager = TabManager.shared
    @State private var showingCreateTab = false
    @State private var newTabName = ""
    
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 16) {
                ForEach(sortedTabs) { tab in
                    TabButton(
                        tab: tab,
                        isActive: tab.id == tabManager.activeTabId
                    )
                    .onTapGesture {
                        tabManager.activeTabId = tab.id
                        tabManager.saveActiveTab()
                    }
                }
                
                // Add tab button
                Button(action: {
                    showingCreateTab = true
                }) {
                    Image(systemName: "plus.circle.fill")
                        .font(.title2)
                        .foregroundColor(.secondary)
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 12)
        }
        .background(.ultraThinMaterial)
        .alert("New Tab", isPresented: $showingCreateTab) {
            TextField("Tab name (e.g., Work)", text: $newTabName)
            Button("Cancel", role: .cancel) {
                newTabName = ""
            }
            Button("Create") {
                createTab()
            }
        } message: {
            Text("What should we call this tab?")
        }
    }
    
    private var sortedTabs: [UserTab] {
        tabManager.tabs.sorted { $0.order < $1.order }
    }
    
    private func createTab() {
        guard !newTabName.isEmpty else { return }
        
        let icon = suggestIcon(for: newTabName)
        let tab = tabManager.createTab(name: newTabName, icon: icon)
        tabManager.activeTabId = tab.id
        tabManager.saveActiveTab()
        
        newTabName = ""
    }
    
    private func suggestIcon(for name: String) -> String {
        let lowercased = name.lowercased()
        
        if lowercased.contains("work") { return "briefcase.fill" }
        if lowercased.contains("health") { return "heart.fill" }
        if lowercased.contains("fitness") { return "figure.run" }
        if lowercased.contains("family") { return "person.2.fill" }
        if lowercased.contains("finance") { return "dollarsign.circle.fill" }
        if lowercased.contains("personal") { return "person.fill" }
        if lowercased.contains("project") { return "folder.fill" }
        if lowercased.contains("home") { return "house.fill" }
        
        return "folder.fill"
    }
}

// MARK: - Tab Button

struct TabButton: View {
    let tab: UserTab
    let isActive: Bool
    
    var body: some View {
        VStack(spacing: 4) {
            Image(systemName: tab.icon)
                .font(.title3)
            
            Text(tab.name)
                .font(.caption)
                .lineLimit(1)
        }
        .foregroundColor(isActive ? .blue : .secondary)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(isActive ? Color.blue.opacity(0.1) : Color.clear)
        )
    }
}

#Preview {
    TabBarView()
}
