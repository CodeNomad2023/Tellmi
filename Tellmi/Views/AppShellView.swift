//
//  AppShellView.swift
//  Tellmi
//
//  Multi-screen shell driven by AppConfig (tab bar foundation).
//

import SwiftUI

struct AppShellView: View {
    @StateObject private var appConfigEngine = AppConfigEngine.shared
    @State private var selectedTabId: UUID?
    @State private var showIntegrations = false
    @State private var showLibrary = false
    
    private var enabledTabs: [AppTabConfig] {
        appConfigEngine.appConfig.tabs.filter { $0.isEnabled }
    }
    
    var body: some View {
        TabView(selection: $selectedTabId) {
            ForEach(enabledTabs) { tab in
                NavigationStack {
                    screenView(for: tab)
                        .navigationTitle(tab.screen.title ?? tab.displayName)
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItemGroup(placement: .topBarTrailing) {
                                Button {
                                    showLibrary = true
                                } label: {
                                    Image(systemName: "books.vertical")
                                }

                                Button {
                                    showIntegrations = true
                                } label: {
                                    Image(systemName: "gearshape")
                                }
                            }
                        }
                }
                .tabItem {
                    Label(tab.displayName, systemImage: tab.icon)
                }
                .tag(Optional(tab.id))
            }
        }
        .onAppear {
            if selectedTabId == nil {
                selectedTabId = appConfigEngine.appConfig.defaultTabId ?? enabledTabs.first?.id
            }
        }
        .sheet(isPresented: $showIntegrations) {
            IntegrationSettingsView()
        }
        .sheet(isPresented: $showLibrary) {
            // TODO: Rebuild LibraryView for panel system
            Text("Library coming soon...")
                .padding()
        }
    }
    
    @ViewBuilder
    private func screenView(for tab: AppTabConfig) -> some View {
        switch tab.screen.type {
        case .dashboard:
            ContentView()
        case .email, .calendar, .tasks, .custom:
            WorkspaceTabView(tab: tab)
        }
    }
    
    private func subtitle(for type: AppScreenType) -> String {
        switch type {
        case .email:
            return "Microsoft email screen foundation ready."
        case .calendar:
            return "Calendar screen foundation ready."
        case .tasks:
            return "Tasks screen foundation ready."
        case .custom:
            return "Custom screen placeholder."
        case .dashboard:
            return ""
        }
    }
}

private struct PlaceholderScreenView: View {
    let title: String
    let subtitle: String
    
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "sparkles.rectangle.stack")
                .font(.system(size: 40))
                .foregroundStyle(.blue)
            
            Text(title)
                .font(.title3)
                .fontWeight(.semibold)
            
            Text(subtitle)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground))
    }
}

#Preview {
    AppShellView()
}
