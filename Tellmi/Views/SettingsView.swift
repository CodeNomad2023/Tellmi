//
//  SettingsView.swift
//  Tellmi
//
//  Settings interface.
//

import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) var dismiss
    @ObservedObject var panelRegistry = PanelRegistry.shared
    @ObservedObject var tabManager = TabManager.shared
    @ObservedObject var authService = MicrosoftAuthService.shared
    @ObservedObject var providerManager = AIProviderManager.shared
    
    @State private var showingAddAccount = false
    @State private var editingAccountId: String?
    @State private var editingAccountName = ""
    
    // Intelligence preferences
    @AppStorage("intelligence.proactive") private var proactiveInsights = true
    @AppStorage("intelligence.trends") private var trendAnalysis = true
    @AppStorage("intelligence.conflicts") private var conflictDetection = true
    
    // Privacy preferences
    @AppStorage("privacy.analytics") private var analyticsEnabled = true
    
    var body: some View {
        NavigationView {
            List {
                Section {
                    NavigationLink(destination: AIProviderSettingsView()) {
                        HStack {
                            Image(systemName: "brain.head.profile")
                                .foregroundColor(.blue)
                                .frame(width: 24)
                            
                            VStack(alignment: .leading, spacing: 4) {
                                Text("AI Provider")
                                    .font(.body)
                                
                                Text(providerManager.currentState.displayName)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            
                            Spacer()
                            
                            // Show usage for free tier
                            if case .freeTier(let used, _) = providerManager.currentState {
                                Text("\(used)/50")
                                    .font(.caption)
                                    .foregroundColor(used >= 45 ? .orange : .secondary)
                            }
                        }
                    }
                } header: {
                    Text("Account")
                } footer: {
                    if providerManager.requestLimitReached() {
                        Text("⚠️ You've reached your free request limit. Upgrade to unlimited or connect your own API key.")
                            .foregroundColor(.orange)
                    }
                }
                
                Section {
                    HStack {
                        Text("Panels")
                        Spacer()
                        Text("\(panelRegistry.panels.count)")
                            .foregroundColor(.secondary)
                    }
                    
                    HStack {
                        Text("Tabs")
                        Spacer()
                        Text("\(tabManager.tabs.count)")
                            .foregroundColor(.secondary)
                    }
                } header: {
                    Text("Stats")
                }
                
                Section {
                    ForEach(authService.accounts) { account in
                        HStack {
                            Image(systemName: "person.crop.circle.fill")
                                .foregroundColor(.blue)
                            
                            VStack(alignment: .leading, spacing: 4) {
                                Text(account.displayName)
                                    .font(.body)
                                
                                if account.id == authService.selectedAccountId {
                                    Text("Active")
                                        .font(.caption)
                                        .foregroundColor(.green)
                                }
                            }
                            
                            Spacer()
                            
                            Button("Rename") {
                                editingAccountId = account.id
                                editingAccountName = account.displayName
                            }
                            .font(.caption)
                            .foregroundColor(.blue)
                        }
                    }
                    
                    Button(action: {
                        Task {
                            try? await authService.signInNewAccount(displayName: "Microsoft Account")
                        }
                    }) {
                        HStack {
                            Image(systemName: "plus.circle.fill")
                            Text("Add Microsoft Account")
                        }
                        .foregroundColor(.blue)
                    }
                } header: {
                    Text("Microsoft Accounts")
                }
                
                Section {
                    NavigationLink(destination: SchedulesSettingsView()) {
                        Label("Schedules", systemImage: "calendar.badge.clock")
                    }
                    
                    NavigationLink(destination: MyFeatureRequestsView()) {
                        Label("My Feature Requests", systemImage: "star.circle")
                    }
                    
                    NavigationLink(destination: FeatureRequestsView()) {
                        Label("All Feature Requests", systemImage: "lightbulb")
                    }
                } header: {
                    Text("Content")
                } footer: {
                    Text("Track your requested features and see what others are asking for.")
                }
                
                Section {
                    Toggle("Proactive Insights", isOn: $proactiveInsights)
                    Toggle("Trend Analysis", isOn: $trendAnalysis)
                    Toggle("Conflict Detection", isOn: $conflictDetection)
                } header: {
                    Text("Intelligence")
                } footer: {
                    Text("Intelligence features analyze your data and provide insights. You can disable them anytime.")
                }
                
                Section {
                    Toggle("Share Usage Analytics", isOn: $analyticsEnabled)
                    
                    Link(destination: URL(string: "https://gettellmi.ai/privacy")!) {
                        HStack {
                            Text("Privacy Policy")
                            Spacer()
                            Image(systemName: "arrow.up.right.square")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                } header: {
                    Text("Privacy & Data")
                } footer: {
                    Text("We collect anonymous usage data to improve Tellmi. Your personal information is never shared. User ID: \(FirebaseService.shared.currentUserId?.prefix(8) ?? "None")")
                }
                
                Section {
                    HStack {
                        Text("Version")
                        Spacer()
                        Text("1.0.0 (MVP)")
                            .foregroundColor(.secondary)
                    }
                } header: {
                    Text("About")
                }
                
                Section {
                    Button("Clear All Data") {
                        clearAllData()
                    }
                    .foregroundColor(.red)
                } header: {
                    Text("Debug")
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
            .sheet(isPresented: Binding(
                get: { editingAccountId != nil },
                set: { if !$0 { editingAccountId = nil } }
            )) {
                if let accountId = editingAccountId {
                    NavigationView {
                        Form {
                            Section {
                                TextField("Account Name", text: $editingAccountName)
                            } header: {
                                Text("Rename Account")
                            } footer: {
                                Text("This name will be used in panel titles (e.g., 'Appax Email', 'Nuventrus Calendar')")
                            }
                        }
                        .navigationTitle("Rename Account")
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                Button("Cancel") {
                                    editingAccountId = nil
                                }
                            }
                            ToolbarItem(placement: .confirmationAction) {
                                Button("Save") {
                                    authService.renameAccount(accountId, to: editingAccountName)
                                    editingAccountId = nil
                                }
                                .disabled(editingAccountName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                            }
                        }
                    }
                }
            }
        }
    }
    
    private func clearAllData() {
        // Clear UserDefaults
        if let bundleID = Bundle.main.bundleIdentifier {
            UserDefaults.standard.removePersistentDomain(forName: bundleID)
        }
        
        // Clear iCloud KVStore
        let store = NSUbiquitousKeyValueStore.default
        store.removeObject(forKey: "com.tellmi.panels.v2")
        store.removeObject(forKey: "com.tellmi.tabs.v2")
        store.removeObject(forKey: "com.tellmi.activeTab.v2")
        store.removeObject(forKey: "com.tellmi.chat.messages")
        store.synchronize()
        
        // Clear in-memory
        PanelRegistry.shared.panels.removeAll()
        TabManager.shared.tabs.removeAll()
        
        print("🗑️ All data cleared!")
        
        // Force app restart
        exit(0)
    }
}

#Preview {
    SettingsView()
}
