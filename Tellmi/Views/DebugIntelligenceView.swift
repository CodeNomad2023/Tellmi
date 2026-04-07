//
//  DebugIntelligenceView.swift
//  Tellmi
//
//  Debug UI for testing intelligence engine conflicts
//  Only included in DEBUG builds.
//

#if DEBUG
import SwiftUI

struct DebugIntelligenceView: View {
    @StateObject private var engine = IntelligenceEngine.shared
    @State private var testLog: [String] = []
    @State private var isRunning = false
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {
                    // Status
                    statusSection
                    
                    Divider()
                    
                    // Conflict Test Scenarios
                    conflictTestsSection
                    
                    Divider()
                    
                    // Results
                    resultsSection
                    
                    Divider()
                    
                    // Test Log
                    logSection
                }
                .padding()
            }
            .navigationTitle("Intelligence Engine Debug")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Clear") {
                        clearAll()
                    }
                }
            }
        }
    }
    
    // MARK: - Status Section
    
    private var statusSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Engine Status")
                .font(.headline)
            
            HStack {
                Text("Active Insights:")
                Spacer()
                Text("\(engine.activeInsights.count)")
                    .fontWeight(.bold)
                    .foregroundColor(engine.activeInsights.count > 0 ? .orange : .secondary)
            }
            
            HStack {
                Text("Recent Conflicts:")
                Spacer()
                Text("\(engine.recentConflicts.count)")
                    .fontWeight(.bold)
                    .foregroundColor(engine.recentConflicts.count > 0 ? .red : .secondary)
            }
            
            HStack {
                Text("Subscriptions:")
                Spacer()
                Text("Active")
                    .foregroundColor(.green)
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(12)
    }
    
    // MARK: - Conflict Test Scenarios
    
    private var conflictTestsSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Test Scenarios")
                .font(.headline)
            
            // Scenario 1: Calendar Event Overlap
            TestScenarioButton(
                title: "Scenario 1: Calendar Overlap",
                description: "Two meetings at 3:00 PM and 3:30 PM",
                icon: "calendar.badge.exclamationmark",
                color: .orange,
                isRunning: isRunning
            ) {
                await runScenario1()
            }
            
            // Scenario 2: Task Due During Meeting
            TestScenarioButton(
                title: "Scenario 2: Task & Meeting Same Day",
                description: "Task due 4pm, meeting at 3:30pm",
                icon: "checklist",
                color: .red,
                isRunning: isRunning
            ) {
                await runScenario2()
            }
            
            // Scenario 3: Triple Booking
            TestScenarioButton(
                title: "Scenario 3: Triple Booking",
                description: "Three meetings at 2:00 PM",
                icon: "exclamationmark.3",
                color: .purple,
                isRunning: isRunning
            ) {
                await runScenario3()
            }
            
            // Scenario 4: No Break Between Meetings
            TestScenarioButton(
                title: "Scenario 4: No Break",
                description: "Meetings at 10am and 10:05am",
                icon: "clock.badge.exclamationmark",
                color: .blue,
                isRunning: isRunning
            ) {
                await runScenario4()
            }
            
            // Scenario 5: All Conflict Types
            TestScenarioButton(
                title: "Scenario 5: Stress Test",
                description: "All conflict types at once",
                icon: "flame",
                color: .red,
                isRunning: isRunning
            ) {
                await runScenario5()
            }
        }
    }
    
    // MARK: - Results Section
    
    private var resultsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Detected Insights")
                .font(.headline)
            
            if engine.activeInsights.isEmpty {
                Text("No insights detected yet")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .padding()
            } else {
                ForEach(engine.activeInsights) { insight in
                    InsightCard(insight: insight)
                }
            }
        }
    }
    
    // MARK: - Log Section
    
    private var logSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Test Log")
                .font(.headline)
            
            if testLog.isEmpty {
                Text("No tests run yet")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .padding()
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(testLog.indices, id: \.self) { index in
                        Text(testLog[index])
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                .padding()
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(.systemGray6))
                .cornerRadius(8)
            }
        }
    }
    
    // MARK: - Test Scenarios
    
    private func runScenario1() async {
        isRunning = true
        log("🧪 Running Scenario 1: Calendar Overlap")
        
        let now = Date()
        let calendar = Calendar.current
        let today3PM = calendar.date(bySettingHour: 15, minute: 0, second: 0, of: now)!
        let today330PM = calendar.date(bySettingHour: 15, minute: 30, second: 0, of: now)!
        
        let event1 = CalendarEventBridge(
            id: UUID().uuidString,
            title: "Team Meeting",
            calendarName: "Work",
            startDate: today3PM
        )
        
        let event2 = CalendarEventBridge(
            id: UUID().uuidString,
            title: "Client Call",
            calendarName: "Work",
            startDate: today330PM
        )
        
        let calendarData = CalendarBridgeData(
            eventCount: 2,
            events: [event1, event2],
            timestamp: Date().timeIntervalSince1970
        )
        
        do {
            try await TellmiPlatform.shared.dataStore.write(
                namespace: "calendar.events",
                data: calendarData,
                appletId: "com.tellmi.debug"
            )
            log("✅ Created 2 overlapping events")
            log("   - Team Meeting: 3:00 PM")
            log("   - Client Call: 3:30 PM")
        } catch {
            log("❌ Error: \(error.localizedDescription)")
        }
        
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        
        let conflictInsights = engine.activeInsights.filter { $0.type == .conflict }
        log("📊 Result: \(conflictInsights.count) conflict(s) detected")
        
        isRunning = false
    }
    
    private func runScenario2() async {
        isRunning = true
        log("🧪 Running Scenario 2: Task & Meeting Same Day")
        
        let now = Date()
        let calendar = Calendar.current
        let today330PM = calendar.date(bySettingHour: 15, minute: 30, second: 0, of: now)!
        let today4PM = calendar.date(bySettingHour: 16, minute: 0, second: 0, of: now)!
        
        let event = CalendarEventBridge(
            id: UUID().uuidString,
            title: "Project Review",
            calendarName: "Work",
            startDate: today330PM
        )
        
        let calendarData = CalendarBridgeData(
            eventCount: 1,
            events: [event],
            timestamp: Date().timeIntervalSince1970
        )
        
        let task = TaskBridge(
            id: UUID().uuidString,
            title: "Submit Report",
            isCompleted: false,
            dueDate: today4PM
        )
        
        let tasksData = TaskBridgeData(
            taskCount: 1,
            tasks: [task],
            timestamp: Date().timeIntervalSince1970
        )
        
        do {
            try await TellmiPlatform.shared.dataStore.write(
                namespace: "calendar.events",
                data: calendarData,
                appletId: "com.tellmi.debug"
            )
            try await TellmiPlatform.shared.dataStore.write(
                namespace: "tasks.list",
                data: tasksData,
                appletId: "com.tellmi.debug"
            )
            log("✅ Created event + task")
            log("   - Project Review: 3:30 PM")
            log("   - Submit Report due: 4:00 PM")
        } catch {
            log("❌ Error: \(error.localizedDescription)")
        }
        
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        
        let conflictInsights = engine.activeInsights.filter { $0.type == .conflict }
        log("📊 Result: \(conflictInsights.count) conflict(s) detected")
        
        isRunning = false
    }
    
    private func runScenario3() async {
        isRunning = true
        log("🧪 Running Scenario 3: Triple Booking")
        
        let now = Date()
        let calendar = Calendar.current
        let today2PM = calendar.date(bySettingHour: 14, minute: 0, second: 0, of: now)!
        
        let event1 = CalendarEventBridge(
            id: UUID().uuidString,
            title: "Board Meeting",
            calendarName: "Work",
            startDate: today2PM
        )
        
        let event2 = CalendarEventBridge(
            id: UUID().uuidString,
            title: "Team Standup",
            calendarName: "Work",
            startDate: today2PM
        )
        
        let event3 = CalendarEventBridge(
            id: UUID().uuidString,
            title: "Client Demo",
            calendarName: "Sales",
            startDate: today2PM
        )
        
        let calendarData = CalendarBridgeData(
            eventCount: 3,
            events: [event1, event2, event3],
            timestamp: Date().timeIntervalSince1970
        )
        
        do {
            try await TellmiPlatform.shared.dataStore.write(
                namespace: "calendar.events",
                data: calendarData,
                appletId: "com.tellmi.debug"
            )
            log("✅ Created 3 overlapping events at 2:00 PM")
            log("   - Board Meeting")
            log("   - Team Standup")
            log("   - Client Demo")
        } catch {
            log("❌ Error: \(error.localizedDescription)")
        }
        
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        
        let conflictInsights = engine.activeInsights.filter { $0.type == .conflict }
        log("📊 Result: \(conflictInsights.count) conflict(s) detected")
        
        isRunning = false
    }
    
    private func runScenario4() async {
        isRunning = true
        log("🧪 Running Scenario 4: No Break Between Meetings")
        
        let now = Date()
        let calendar = Calendar.current
        let today10AM = calendar.date(bySettingHour: 10, minute: 0, second: 0, of: now)!
        let today1005AM = calendar.date(bySettingHour: 10, minute: 5, second: 0, of: now)!
        
        let event1 = CalendarEventBridge(
            id: UUID().uuidString,
            title: "Morning Sync",
            calendarName: "Work",
            startDate: today10AM
        )
        
        let event2 = CalendarEventBridge(
            id: UUID().uuidString,
            title: "Product Review",
            calendarName: "Work",
            startDate: today1005AM
        )
        
        let calendarData = CalendarBridgeData(
            eventCount: 2,
            events: [event1, event2],
            timestamp: Date().timeIntervalSince1970
        )
        
        do {
            try await TellmiPlatform.shared.dataStore.write(
                namespace: "calendar.events",
                data: calendarData,
                appletId: "com.tellmi.debug"
            )
            log("✅ Created back-to-back meetings")
            log("   - Morning Sync: 10:00 AM")
            log("   - Product Review: 10:05 AM")
            log("   - Gap: 5 minutes")
        } catch {
            log("❌ Error: \(error.localizedDescription)")
        }
        
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        
        let conflictInsights = engine.activeInsights.filter { $0.type == .conflict }
        log("📊 Result: \(conflictInsights.count) conflict(s) detected")
        
        isRunning = false
    }
    
    private func runScenario5() async {
        isRunning = true
        log("🧪 Running Scenario 5: Stress Test (All Conflicts)")
        
        await runScenario1()
        try? await Task.sleep(nanoseconds: 500_000_000)
        
        await runScenario2()
        try? await Task.sleep(nanoseconds: 500_000_000)
        
        await runScenario3()
        try? await Task.sleep(nanoseconds: 500_000_000)
        
        await runScenario4()
        
        let totalConflicts = engine.activeInsights.filter { $0.type == .conflict }.count
        log("📊 STRESS TEST COMPLETE")
        log("   Total conflicts detected: \(totalConflicts)")
        
        isRunning = false
    }
    
    // MARK: - Helpers
    
    private func log(_ message: String) {
        let timestamp = DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium)
        testLog.append("[\(timestamp)] \(message)")
    }
    
    private func clearAll() {
        engine.activeInsights.removeAll()
        engine.recentConflicts.removeAll()
        testLog.removeAll()
        log("🗑️ Cleared all data")
    }
}

// MARK: - Supporting Views

struct TestScenarioButton: View {
    let title: String
    let description: String
    let icon: String
    let color: Color
    let isRunning: Bool
    let action: () async -> Void
    
    var body: some View {
        Button {
            Task {
                await action()
            }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.title2)
                    .foregroundColor(color)
                    .frame(width: 40)
                
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.headline)
                        .foregroundColor(.primary)
                    
                    Text(description)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                if isRunning {
                    ProgressView()
                } else {
                    Image(systemName: "play.circle.fill")
                        .font(.title2)
                        .foregroundColor(.blue)
                }
            }
            .padding()
            .background(Color(.systemGray6))
            .cornerRadius(12)
        }
        .disabled(isRunning)
    }
}

#endif
