//
//  TellmiApp.swift
//  Tellmi
//
//  Main app entry point - unified panel system.
//

import SwiftUI
import UserNotifications

@main
struct TellmiApp: App {
    @StateObject private var panelRegistry = PanelRegistry.shared
    @StateObject private var tabManager = TabManager.shared
    @StateObject private var providerManager = AIProviderManager.shared
    @State private var showingSplash = false
    @State private var needsProviderOnboarding = false
    @Environment(\.scenePhase) private var scenePhase
    
    init() {
        // Services are initialized in their own init methods
        // Intelligence engine started in task below
        
        // Check if AI provider is configured
        let defaults = UserDefaults.standard
        if defaults.data(forKey: "ai_provider_state") == nil {
            // First launch - need to choose provider
            _needsProviderOnboarding = State(initialValue: true)
        }
    }
    
    var body: some Scene {
        WindowGroup {
            Group {
                if needsProviderOnboarding {
                    // BYOL onboarding (choose AI provider)
                    ProviderSelectionView()
                        .onDisappear {
                            needsProviderOnboarding = false
                        }
                } else if showingSplash {
                    // First time creating workspace
                    FirstLaunchView(showingSplash: $showingSplash)
                } else {
                    // Main app
                    MainView()
                }
            }
            .task {
                await initializeApp()
                checkFirstLaunch()
            }
            .onChange(of: scenePhase) { _, newPhase in
                if newPhase == .active {
                    // Clear badge when app becomes active
                    clearNotificationBadge()
                    
                    // Check and reset free tier if needed
                    Task {
                        await MainActor.run {
                            providerManager.checkAndResetFreeTier()
                        }
                    }
                }
            }
        }
    }
    
    // MARK: - Initialization
    
    @MainActor
    private func initializeApp() async {
        print("🚀 Tellmi initializing...")
        
        // Initialize Firebase
        FirebaseService.shared.initialize()
        
        // Sign in anonymously (if not already signed in)
        if FirebaseService.shared.currentUserId == nil {
            do {
                try await FirebaseService.shared.signInAnonymously()
            } catch {
                print("⚠️ Firebase auth failed: \(error)")
                // Continue anyway - app works without Firebase
            }
        }
        
        // Load persisted data (already done in service init)
        print("🚀   Panels: \(PanelRegistry.shared.panels.count)")
        print("🚀   Tabs: \(TabManager.shared.tabs.count)")
        
        // Register built-in applets
        await registerBuiltInApplets()
        
        // Load scheduled tasks
        let tasks = AppConfigEngine.shared.scheduledTasks()
        ScheduledContentManager.shared.reloadFromConfig(tasks)
        print("🚀   Scheduled tasks: \(tasks.count)")
        
        // Start intelligence engine
        IntelligenceEngine.shared.start()
        
        print("🚀 Tellmi ready!")
    }
    
    @MainActor
    private func checkFirstLaunch() {
        // Show splash ONLY if no tabs exist (never get stuck)
        showingSplash = TabManager.shared.tabs.isEmpty
    }
    
    @MainActor
    private func registerBuiltInApplets() async {
        print("🚀 Registering built-in applets...")
        
        // Workspace panels (real functionality)
        let workspacePanels: [AppletManifest] = AppletManifest.workspacePanels
        
        // Sample applets (for testing/examples)
        let sampleApplets: [AppletManifest] = [
            .quoteSample,
            .waterTrackerSample,
            .mealPlanSample,
            .shoppingListSample
        ]
        
        let builtInApplets = workspacePanels + sampleApplets
        
        var registered = 0
        for applet in builtInApplets {
            do {
                try await TellmiPlatform.shared.registerApplet(applet)
                registered += 1
                print("🚀   ✅ \(applet.name)")
            } catch {
                print("🚀   ❌ Failed to register \(applet.name): \(error)")
            }
        }
        
        print("🚀 Registered \(registered)/\(builtInApplets.count) applets")
    }
    
    @MainActor
    private func clearNotificationBadge() {
        Task {
            do {
                try await UNUserNotificationCenter.current().setBadgeCount(0)
                print("🔔 Notification badge cleared")
            } catch {
                print("⚠️ Failed to clear badge: \(error)")
            }
        }
    }
}
