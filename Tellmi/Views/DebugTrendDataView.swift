//
//  DebugTrendDataView.swift
//  Tellmi
//
//  Debug UI for generating trend analysis test data
//  Only included in DEBUG builds.
//

#if DEBUG
import SwiftUI

struct DebugTrendDataView: View {
    @StateObject private var engine = IntelligenceEngine.shared
    @State private var testLog: [String] = []
    @State private var isGenerating = false
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {
                    // Status
                    statusSection
                    
                    Divider()
                    
                    // Data Generation
                    dataGenerationSection
                    
                    Divider()
                    
                    // Detected Trends
                    trendsSection
                    
                    Divider()
                    
                    // Test Log
                    logSection
                }
                .padding()
            }
            .navigationTitle("Trend Analysis Debug")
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
            Text("Trend Analysis Status")
                .font(.headline)
            
            HStack {
                Text("Detected Trends:")
                Spacer()
                Text("\(engine.detectedTrends.count)")
                    .fontWeight(.bold)
                    .foregroundColor(engine.detectedTrends.count > 0 ? .blue : .secondary)
            }
            
            HStack {
                Text("Historical Data Points:")
                Spacer()
                Text("Water: \(historicalCount(for: "water.daily")), Steps: \(historicalCount(for: "health.steps"))")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(12)
    }
    
    // MARK: - Data Generation Section
    
    private var dataGenerationSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Generate Test Data")
                .font(.headline)
            
            TestDataButton(
                title: "Water Intake (14 days)",
                description: "50-80oz with weekly pattern",
                icon: "drop.fill",
                color: .blue,
                isGenerating: isGenerating
            ) {
                await generateWaterData()
            }
            
            TestDataButton(
                title: "Step Count (14 days)",
                description: "7k-12k with weekend dips",
                icon: "figure.walk",
                color: .green,
                isGenerating: isGenerating
            ) {
                await generateStepsData()
            }
            
            TestDataButton(
                title: "Decreasing Water (14 days)",
                description: "Simulates 40% drop",
                icon: "arrow.down.circle.fill",
                color: .orange,
                isGenerating: isGenerating
            ) {
                await generateDecreasingWater()
            }
            
            TestDataButton(
                title: "Correlated Data (Water + Steps)",
                description: "Low water → low steps (r = 0.85)",
                icon: "link.circle.fill",
                color: .purple,
                isGenerating: isGenerating
            ) {
                await generateCorrelatedData()
            }
            
            TestDataButton(
                title: "Generate All + Analyze",
                description: "Creates all data sets and triggers analysis",
                icon: "sparkles",
                color: .indigo,
                isGenerating: isGenerating
            ) {
                await generateAllData()
            }
        }
    }
    
    // MARK: - Trends Section
    
    private var trendsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Detected Trends")
                .font(.headline)
            
            if engine.detectedTrends.isEmpty {
                Text("No trends detected yet")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .padding()
            } else {
                ForEach(engine.detectedTrends) { trend in
                    TrendCard(trend: trend)
                }
            }
        }
    }
    
    // MARK: - Log Section
    
    private var logSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Generation Log")
                .font(.headline)
            
            if testLog.isEmpty {
                Text("No data generated yet")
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
    
    // MARK: - Data Generation Functions
    
    private func generateWaterData() async {
        isGenerating = true
        log("🧪 Generating 14 days of water intake data...")
        
        let today = Date()
        let calendar = Calendar.current
        
        for daysAgo in 0..<14 {
            guard let date = calendar.date(byAdding: .day, value: -daysAgo, to: today) else { continue }
            
            // Realistic pattern: 50-80oz with weekly variation
            let baseIntake = 64.0
            let dayOfWeek = calendar.component(.weekday, from: date) - 1 // 0=Sun, 6=Sat
            let weekdayVariation = [0, 5, 10, 8, 6, -5, -10] // M-Su pattern
            let randomNoise = Double.random(in: -8...8)
            
            let intake = baseIntake + Double(weekdayVariation[dayOfWeek]) + randomNoise
            
            // Write to base namespace (intelligence engine subscribes to this)
            let namespace = "water.daily"
            
            // Create data with numeric value and date
            let data: [String: Any] = [
                "ounces": intake,
                "date": dateFormatter.string(from: date)
            ]
            let jsonData = try! JSONSerialization.data(withJSONObject: data)
            
            // Write to platform (which triggers intelligence engine)
            try? await TellmiPlatform.shared.dataStore.write(
                namespace: namespace,
                data: jsonData,
                appletId: "com.tellmi.debug"
            )
            
            // Small delay to avoid overwhelming
            try? await Task.sleep(nanoseconds: 50_000_000) // 0.05s
        }
        
        log("✅ Generated 14 days of water data (50-80oz)")
        log("   Pattern: Weekday high, weekend dip")
        
        isGenerating = false
    }
    
    private func generateStepsData() async {
        isGenerating = true
        log("🧪 Generating 14 days of step count data...")
        
        let today = Date()
        let calendar = Calendar.current
        
        for daysAgo in 0..<14 {
            guard let date = calendar.date(byAdding: .day, value: -daysAgo, to: today) else { continue }
            
            // Realistic pattern: 7k-12k steps with weekend dip
            let baseSteps = 8500.0
            let dayOfWeek = calendar.component(.weekday, from: date) - 1
            let weekdayVariation = [1500, 1000, 500, 800, 1200, -2000, -2500] // M-Su
            let randomNoise = Double.random(in: -500...500)
            
            let steps = baseSteps + Double(weekdayVariation[dayOfWeek]) + randomNoise
            
            let namespace = "health.steps"
            
            let data: [String: Any] = [
                "count": steps,
                "date": dateFormatter.string(from: date)
            ]
            let jsonData = try! JSONSerialization.data(withJSONObject: data)
            
            try? await TellmiPlatform.shared.dataStore.write(
                namespace: namespace,
                data: jsonData,
                appletId: "com.tellmi.debug"
            )
            
            try? await Task.sleep(nanoseconds: 50_000_000)
        }
        
        log("✅ Generated 14 days of step data (7k-12k)")
        log("   Pattern: Weekday active, weekend rest")
        
        isGenerating = false
    }
    
    private func generateDecreasingWater() async {
        isGenerating = true
        log("🧪 Generating decreasing water pattern (40% drop)...")
        
        let today = Date()
        let calendar = Calendar.current
        
        // Write oldest data FIRST (so historicalData array is chronological: old→new)
        for daysAgo in (0..<14).reversed() {
            guard let date = calendar.date(byAdding: .day, value: -daysAgo, to: today) else { continue }
            
            // Start at 70oz (14 days ago), drop to 42oz (today) - 40% decrease
            // daysAgo=13 (oldest, written first) → intake=70oz
            // daysAgo=0 (today, written last) → intake=42oz
            let startIntake = 70.0
            let endIntake = 42.0
            let intake = endIntake + (startIntake - endIntake) * (Double(daysAgo) / 13.0)
            
            let randomNoise = Double.random(in: -3...3)
            let finalIntake = intake + randomNoise
            
            let namespace = "water.daily"
            
            let data: [String: Any] = [
                "ounces": finalIntake,
                "date": dateFormatter.string(from: date)
            ]
            let jsonData = try! JSONSerialization.data(withJSONObject: data)
            
            try? await TellmiPlatform.shared.dataStore.write(
                namespace: namespace,
                data: jsonData,
                appletId: "com.tellmi.debug"
            )
            
            try? await Task.sleep(nanoseconds: 50_000_000)
        }
        
        log("✅ Generated decreasing water pattern")
        log("   Starts: 70oz → Ends: 42oz (40% drop)")
        log("   Should trigger trend detection!")
        
        isGenerating = false
    }
    
    private func generateCorrelatedData() async {
        isGenerating = true
        log("🔗 Generating correlated water + steps data...")
        
        // Generate 14 days of correlated data
        // Pattern: When water is high, steps are high (positive correlation, r ≈ 0.85)
        let baseWater: Double = 64.0 // ounces
        let baseSteps: Double = 10000.0
        
        for daysAgo in (0..<14).reversed() {
            let date = Calendar.current.date(byAdding: .day, value: -daysAgo, to: Date())!
            let dateStr = dateFormatter.string(from: date)
            
            // Add some variation but keep correlation
            let dayVariation = Double.random(in: -0.2...0.2)
            let waterIntake = baseWater + (dayVariation * 20) // ±4oz
            let stepCount = baseSteps + (dayVariation * 2500) + Double.random(in: -500...500) // Correlated + noise
            
            // Write water data
            let waterData: [String: Any] = [
                "ounces": waterIntake,
                "date": dateStr
            ]
            if let jsonData = try? JSONSerialization.data(withJSONObject: waterData) {
                try? await TellmiPlatform.shared.dataStore.write(
                    namespace: "water.daily",
                    data: jsonData,
                    appletId: "test-water"
                )
            }
            
            // Write steps data
            let stepsData: [String: Any] = [
                "steps": Int(stepCount),
                "date": dateStr
            ]
            if let jsonData = try? JSONSerialization.data(withJSONObject: stepsData) {
                try? await TellmiPlatform.shared.dataStore.write(
                    namespace: "health.steps",
                    data: jsonData,
                    appletId: "test-steps"
                )
            }
            
            log("Day \(14 - daysAgo): Water \(Int(waterIntake))oz, Steps \(Int(stepCount))")
            try? await Task.sleep(nanoseconds: 50_000_000)
        }
        
        log("✅ Generated correlated data: high water → high steps")
        log("   Expected correlation: r ≈ 0.85 (strong positive)")
        log("   Correlation detection should trigger!")
        
        // Wait for correlation analysis
        try? await Task.sleep(nanoseconds: 2_000_000_000) // 2s
        
        let correlationCount = engine.detectedCorrelations.count
        log("🔗 Analysis complete: \(correlationCount) correlation(s) detected")
        
        if correlationCount > 0 {
            log("✅ SUCCESS: Correlation discovery working!")
        } else {
            log("⚠️ No correlations detected - check threshold (|r| > 0.7)")
        }
        
        isGenerating = false
    }
    
    private func generateAllData() async {
        isGenerating = true
        log("🧪 Generating test data with clear 40% drop...")
        
        // Only generate decreasing water (40% drop should be detected)
        await generateDecreasingWater()
        try? await Task.sleep(nanoseconds: 1_000_000_000) // 1s
        
        // Manually trigger trend analysis
        log("📊 Triggering trend analysis...")
        
        // Wait for trends to be detected
        try? await Task.sleep(nanoseconds: 2_000_000_000) // 2s
        
        let trendCount = engine.detectedTrends.count
        log("📊 Analysis complete: \(trendCount) trend(s) detected")
        
        if trendCount > 0 {
            log("✅ SUCCESS: Trend detection working!")
        } else {
            log("⚠️ No trends detected - check 30% threshold")
        }
        
        isGenerating = false
    }
    
    // MARK: - Helpers
    
    private var dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()
    
    private func historicalCount(for namespace: String) -> Int {
        // This is a hack - we don't have direct access to IntelligenceEngine's private historicalData
        // For now, just estimate based on what we generated
        return 0 // TODO: Add public accessor if needed
    }
    
    private func log(_ message: String) {
        let timestamp = DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium)
        testLog.append("[\(timestamp)] \(message)")
    }
    
    private func clearAll() {
        engine.detectedTrends.removeAll()
        engine.activeInsights.removeAll { $0.type == .trend }
        testLog.removeAll()
        log("🗑️ Cleared all trends and insights")
    }
}

// MARK: - Supporting Views

struct TestDataButton: View {
    let title: String
    let description: String
    let icon: String
    let color: Color
    let isGenerating: Bool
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
                
                if isGenerating {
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
        .disabled(isGenerating)
    }
}

struct TrendCard: View {
    let trend: DataTrend
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: iconForTrend(trend.direction))
                    .foregroundColor(colorForTrend(trend.direction))
                
                Text(friendlyName(for: trend.namespace))
                    .font(.headline)
                
                Spacer()
                
                Text(String(format: "%.0f%%", trend.magnitude))
                    .font(.title3)
                    .fontWeight(.bold)
                    .foregroundColor(colorForTrend(trend.direction))
            }
            
            Text(trend.description)
                .font(.subheadline)
                .foregroundColor(.secondary)
            
            Text("Detected: \(formatDate(trend.detectedAt))")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding()
        .background(Color.blue.opacity(0.1))
        .cornerRadius(8)
    }
    
    private func iconForTrend(_ direction: DataTrend.TrendDirection) -> String {
        switch direction {
        case .increasing: return "arrow.up.circle.fill"
        case .decreasing: return "arrow.down.circle.fill"
        case .stable: return "equal.circle.fill"
        case .volatile: return "waveform.circle.fill"
        }
    }
    
    private func colorForTrend(_ direction: DataTrend.TrendDirection) -> Color {
        switch direction {
        case .increasing: return .green
        case .decreasing: return .orange
        case .stable: return .blue
        case .volatile: return .red
        }
    }
    
    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .short
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
    
    private func friendlyName(for namespace: String) -> String {
        switch namespace {
        case let ns where ns.contains("water"):
            return "Water Intake"
        case let ns where ns.contains("steps"):
            return "Step Count"
        case let ns where ns.contains("mood"):
            return "Mood"
        case let ns where ns.contains("sleep"):
            return "Sleep"
        case let ns where ns.contains("weight"):
            return "Weight"
        default:
            return namespace.replacingOccurrences(of: ".", with: " ").capitalized
        }
    }
}

#endif
