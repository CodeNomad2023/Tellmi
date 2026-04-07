//
//  MainView.swift
//  Tellmi
//
//  Main app view - tab system with chat and intelligence.
//

import SwiftUI

struct MainView: View {
    @ObservedObject var tabManager = TabManager.shared
    @State private var showingChat = false
    @State private var showingIntelligence = false
    @State private var showingSettings = false
    @State private var showingCelebration = false
    @State private var toolbarVisible = false  // State to force toolbar render
    
    var body: some View {
        NavigationView {
            ZStack {
                // Active tab content
                if let activeTab = tabManager.tabs.first(where: { $0.id == tabManager.activeTabId }) {
                    TabContentView(tab: activeTab)
                } else {
                    // No tabs - show welcome
                    EmptyTabView()
                }
                
                // Intelligence slide-out
                if showingIntelligence {
                    IntelligenceSlideOut(isPresented: $showingIntelligence)
                }
                
                // Celebration overlay
                if showingCelebration {
                    ConfettiView()
                        .ignoresSafeArea()
                        .allowsHitTesting(false)
                        .onAppear {
                            // Auto-dismiss after 3 seconds
                            DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                                showingCelebration = false
                            }
                        }
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: .celebrationTriggered)) { _ in
                triggerCelebration()
            }
            .navigationTitle(currentTabName)
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                // Force toolbar to render immediately
                DispatchQueue.main.async {
                    toolbarVisible = true
                }
            }
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button(action: { showingSettings = true }) {
                        Image(systemName: "gearshape")
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    HStack(spacing: 16) {
                        Button(action: { showingIntelligence.toggle() }) {
                            Image(systemName: "brain")
                                .symbolRenderingMode(.hierarchical)
                        }
                        
                        Button(action: { showingChat.toggle() }) {
                            Image(systemName: "message")
                                .symbolRenderingMode(.hierarchical)
                        }
                    }
                }
            }
            .id(toolbarVisible)  // Force view refresh when state changes
            .safeAreaInset(edge: .bottom) {
                TabBarView()
            }
            .sheet(isPresented: $showingChat) {
                ChatView(isPresented: $showingChat)
            }
            .sheet(isPresented: $showingSettings) {
                SettingsView()
            }
        }
    }
    
    private var currentTabName: String {
        guard let activeTab = tabManager.tabs.first(where: { $0.id == tabManager.activeTabId }) else {
            return "Tellmi"
        }
        return activeTab.name
    }
    
    private func triggerCelebration() {
        showingCelebration = true
        
        // Haptic feedback
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.success)
    }
}

// MARK: - Empty Tab View

struct EmptyTabView: View {
    var body: some View {
        VStack(spacing: 24) {
            Image(systemName: "sparkles")
                .font(.system(size: 60))
                .foregroundColor(.blue)
            
            Text("Your workspace is empty")
                .font(.title2)
                .fontWeight(.semibold)
            
            Text("Tap the message icon to start building")
                .font(.body)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
            
            Text("Try: \"Track my water\" or \"Show my calendar\"")
                .font(.caption)
                .foregroundColor(.secondary)
                .padding(.top, 8)
        }
        .padding()
    }
}

#Preview {
    MainView()
}
