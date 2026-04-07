//
//  HealthKitPanelView.swift
//  Tellmi
//
//  HealthKit panel for steps, activity, health data
//

import SwiftUI
import HealthKit

struct HealthKitPanelView: View {
    let panel: AppletPanel
    
    @ObservedObject private var registry = PanelRegistry.shared
    @State private var value: Double = 0
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var authStatus: HKAuthorizationStatus = .notDetermined
    
    private let healthStore = HKHealthStore()
    
    // Config-driven health metric metadata
    private var healthKitIdentifier: HKQuantityTypeIdentifier {
        guard let metadata = panel.config.dataBinding.metadata,
              let identifierString = metadata["healthKitIdentifier"]?.value as? String else {
            print("⚠️ Missing healthKitIdentifier in metadata, defaulting to stepCount")
            return .stepCount
        }
        
        // HKQuantityTypeIdentifier is just a String typedef, so we can use it directly
        return HKQuantityTypeIdentifier(rawValue: identifierString)
    }
    
    private var unit: HKUnit {
        guard let metadata = panel.config.dataBinding.metadata,
              let unitString = metadata["unit"]?.value as? String else {
            print("⚠️ Missing unit in metadata, defaulting to count")
            return .count()
        }
        
        // Map unit string to HKUnit
        switch unitString {
        case "count": return .count()
        case "hour": return .hour()
        case "minute": return .minute()
        case "kilocalorie": return .kilocalorie()
        case "mile": return .mile()
        case "kilometer": return HKUnit.meterUnit(with: .kilo)
        default:
            print("⚠️ Unknown unit '\(unitString)', defaulting to count")
            return .count()
        }
    }
    
    private var label: String {
        guard let metadata = panel.config.dataBinding.metadata,
              let labelString = metadata["label"]?.value as? String else {
            return "today"
        }
        return labelString
    }
    
    private func formatValue(_ value: Double) -> String {
        guard let metadata = panel.config.dataBinding.metadata,
              let formatPattern = metadata["formatPattern"]?.value as? String else {
            return String(format: "%.0f", value)  // Default: no decimals
        }
        return String(format: formatPattern, value)
    }
    
    // All HealthKit types we want to read
    private static let healthTypesToRead: Set<HKObjectType> = {
        var types = Set<HKObjectType>()
        print("🏥 Building healthTypesToRead set...")
        
        // Activity & Fitness
        if let stepCount = HKQuantityType.quantityType(forIdentifier: .stepCount) {
            types.insert(stepCount)
        }
        if let distanceWalking = HKQuantityType.quantityType(forIdentifier: .distanceWalkingRunning) {
            types.insert(distanceWalking)
        }
        if let flightsClimbed = HKQuantityType.quantityType(forIdentifier: .flightsClimbed) {
            types.insert(flightsClimbed)
        }
        if let activeEnergy = HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned) {
            types.insert(activeEnergy)
        }
        if let exerciseTime = HKQuantityType.quantityType(forIdentifier: .appleExerciseTime) {
            types.insert(exerciseTime)
        }
        if let standTime = HKQuantityType.quantityType(forIdentifier: .appleStandTime) {
            types.insert(standTime)
        }
        
        // Heart & Vitals
        if let heartRate = HKQuantityType.quantityType(forIdentifier: .heartRate) {
            types.insert(heartRate)
        }
        if let restingHeartRate = HKQuantityType.quantityType(forIdentifier: .restingHeartRate) {
            types.insert(restingHeartRate)
        }
        if let hrv = HKQuantityType.quantityType(forIdentifier: .heartRateVariabilitySDNN) {
            types.insert(hrv)
        }
        
        // Sleep
        if let sleepAnalysis = HKCategoryType.categoryType(forIdentifier: .sleepAnalysis) {
            types.insert(sleepAnalysis)
        }
        
        // Body Measurements
        if let bodyMass = HKQuantityType.quantityType(forIdentifier: .bodyMass) {
            types.insert(bodyMass)
        }
        if let bodyFatPercentage = HKQuantityType.quantityType(forIdentifier: .bodyFatPercentage) {
            types.insert(bodyFatPercentage)
        }
        if let leanBodyMass = HKQuantityType.quantityType(forIdentifier: .leanBodyMass) {
            types.insert(leanBodyMass)
        }
        if let height = HKQuantityType.quantityType(forIdentifier: .height) {
            types.insert(height)
        }
        if let bmi = HKQuantityType.quantityType(forIdentifier: .bodyMassIndex) {
            types.insert(bmi)
        }
        
        // Nutrition
        if let dietaryEnergy = HKQuantityType.quantityType(forIdentifier: .dietaryEnergyConsumed) {
            types.insert(dietaryEnergy)
        }
        if let dietaryProtein = HKQuantityType.quantityType(forIdentifier: .dietaryProtein) {
            types.insert(dietaryProtein)
        }
        if let dietaryCarbs = HKQuantityType.quantityType(forIdentifier: .dietaryCarbohydrates) {
            types.insert(dietaryCarbs)
        }
        if let dietaryFat = HKQuantityType.quantityType(forIdentifier: .dietaryFatTotal) {
            types.insert(dietaryFat)
        }
        if let dietaryWater = HKQuantityType.quantityType(forIdentifier: .dietaryWater) {
            types.insert(dietaryWater)
        }
        if let dietaryCaffeine = HKQuantityType.quantityType(forIdentifier: .dietaryCaffeine) {
            types.insert(dietaryCaffeine)
        }
        
        // Mindfulness & Other
        if let mindfulSession = HKCategoryType.categoryType(forIdentifier: .mindfulSession) {
            types.insert(mindfulSession)
        }
        
        // Workouts
        if let workoutType = HKObjectType.workoutType() as HKObjectType? {
            types.insert(workoutType)
        }
        
        print("🏥 Finished building healthTypesToRead set: \(types.count) types")
        return types
    }()
    
    private var currentPanel: AppletPanel {
        registry.panels[panel.id] ?? panel
    }
    
    var body: some View {
        VStack(spacing: 12) {
            // Header
            HStack {
                Text(currentPanel.config.title)
                    .font(.system(size: 20, weight: .bold))
                
                Spacer()
                
                if isLoading {
                    ProgressView()
                        .scaleEffect(0.8)
                }
            }
            .padding(.horizontal)
            
            Divider()
            
            // Permission check
            if !HKHealthStore.isHealthDataAvailable() {
                VStack(spacing: 16) {
                    Image(systemName: "heart.slash")
                        .font(.system(size: 48))
                        .foregroundColor(.gray)
                    Text("HealthKit Not Available")
                        .font(.headline)
                    Text("Health data is not available on this device")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .padding(40)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if authStatus == .sharingDenied && value == 0 {
                // Only show denied if we actually couldn't load data
                VStack(spacing: 16) {
                    Image(systemName: "heart.text.square")
                        .font(.system(size: 48))
                        .foregroundColor(.red)
                    Text("Health Access Issue")
                        .font(.headline)
                    Text("iOS reports permission denied, but Steps may be enabled in Settings → Health → Data Access & Devices → Tellmi. Try pulling to refresh.")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                    
                    Button("Open Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    }
                    .buttonStyle(.bordered)
                    
                    Button("Try Again") {
                        Task { await loadHealthData() }
                    }
                    .buttonStyle(.borderedProminent)
                }
                .padding(40)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if authStatus == .notDetermined && value == 0 {
                VStack(spacing: 16) {
                    Image(systemName: "figure.walk")
                        .font(.system(size: 48))
                        .foregroundColor(.green)
                    Text("Health Access Required")
                        .font(.headline)
                    Text("Tellmi needs access to read your step count")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    
                    Button("Grant Access") {
                        Task { await requestAccess() }
                    }
                    .buttonStyle(.borderedProminent)
                }
                .padding(40)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let error = errorMessage {
                VStack(spacing: 16) {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.system(size: 48))
                        .foregroundColor(.orange)
                    Text("Error Loading Steps")
                        .font(.headline)
                    Text(error)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    
                    Button("Retry") {
                        Task { await loadHealthData() }
                    }
                    .buttonStyle(.bordered)
                }
                .padding(40)
            } else {
                // Health data display
                VStack(spacing: 20) {
                    // Large number
                    Text(formatValue(value))
                        .font(.system(size: 72, weight: .bold, design: .rounded))
                        .foregroundColor(.green)
                    
                    // Label
                    Text(label)
                        .font(.title3)
                        .foregroundColor(.secondary)
                    
                    // Progress ring (if goal exists)
                    if let goalValue = currentPanel.config.dataBinding.goalValue?.value as? Double,
                       goalValue > 0 {
                        VStack(spacing: 8) {
                            ZStack {
                                Circle()
                                    .stroke(Color.gray.opacity(0.2), lineWidth: 12)
                                    .frame(width: 120, height: 120)
                                
                                Circle()
                                    .trim(from: 0, to: min(CGFloat(value) / CGFloat(goalValue), 1.0))
                                    .stroke(Color.green, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                                    .frame(width: 120, height: 120)
                                    .rotationEffect(.degrees(-90))
                                    .animation(.easeInOut, value: value)
                                
                                VStack(spacing: 4) {
                                    Text("\(Int((value / goalValue) * 100))%")
                                        .font(.title2)
                                        .bold()
                                    Text("of goal")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                            }
                            
                            Text("Goal: \(formatValue(goalValue))")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        }
                        .padding(.top, 20)
                    }
                    
                    Spacer()
                }
                .padding()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .task {
            print("🏥 Panel .task running - attempting to load steps")
            
            // Don't check auth status - iOS HealthKit privacy makes it unreliable
            // Instead, just try loading. If we don't have permission, query will fail
            // and we'll show the permission prompt based on the error
            
            guard let stepType = HKQuantityType.quantityType(forIdentifier: .stepCount) else {
                print("❌ Could not create stepCount quantity type")
                return
            }
            
            // Try loading immediately
            await loadHealthData()
            
            // After first load attempt, check if we got an error
            // If errorMessage is set, we don't have permission
            if errorMessage != nil {
                let status = healthStore.authorizationStatus(for: stepType)
                print("📊 Load failed, checking auth status: \(status.rawValue)")
                await MainActor.run {
                    authStatus = status
                }
            }
        }
        .refreshControl {
            await loadHealthData()
        }
    }
    
    private func checkAuthStatus() async {
        guard let stepType = HKQuantityType.quantityType(forIdentifier: .stepCount) else {
            return
        }
        
        let status = healthStore.authorizationStatus(for: stepType)
        await MainActor.run {
            authStatus = status
        }
    }
    
    private func requestAccess() async {
        print("🏥 Requesting HealthKit access for \(Self.healthTypesToRead.count) types")
        
        do {
            // Request access to ALL health types at once
            try await healthStore.requestAuthorization(toShare: [], read: Self.healthTypesToRead)
            
            print("✅ HealthKit authorization request completed")
            
            // Check actual status after a brief delay
            try? await Task.sleep(nanoseconds: 500_000_000)  // 0.5 seconds
            
            guard let stepType = HKQuantityType.quantityType(forIdentifier: .stepCount) else {
                return
            }
            
            let actualStatus = healthStore.authorizationStatus(for: stepType)
            print("📊 Actual auth status after request: \(actualStatus.rawValue)")
            
            await MainActor.run {
                authStatus = actualStatus
            }
            
            if actualStatus == .sharingAuthorized {
                await loadHealthData()
            } else {
                print("⚠️ Status is not authorized: \(actualStatus.rawValue)")
                print("   0 = notDetermined, 1 = sharingDenied, 2 = sharingAuthorized")
            }
        } catch {
            print("❌ HealthKit authorization error: \(error)")
            await MainActor.run {
                errorMessage = error.localizedDescription
            }
        }
    }
    
    private func loadHealthData() async {
        print("🏃 loadHealthData() called for identifier: \(healthKitIdentifier.rawValue)")
        
        guard let quantityType = HKQuantityType.quantityType(forIdentifier: healthKitIdentifier) else {
            print("❌ Could not create quantity type for \(healthKitIdentifier.rawValue)")
            return
        }
        
        await MainActor.run {
            isLoading = true
            errorMessage = nil
        }
        
        let calendar = Calendar.current
        let now = Date()
        let startOfDay = calendar.startOfDay(for: now)
        let predicate = HKQuery.predicateForSamples(withStart: startOfDay, end: now, options: .strictStartDate)
        
        print("📅 Query range: \(startOfDay) to \(now)")
        
        let query = HKStatisticsQuery(quantityType: quantityType, quantitySamplePredicate: predicate, options: .cumulativeSum) { _, result, error in
            if let error = error {
                print("❌ HealthKit query error: \(error)")
                Task { @MainActor in
                    self.errorMessage = error.localizedDescription
                    self.isLoading = false
                }
                return
            }
            
            let healthValue = result?.sumQuantity()?.doubleValue(for: self.unit) ?? 0
            print("✅ HealthKit query succeeded: \(healthValue) \(self.unit)")
            
            Task { @MainActor in
                self.value = healthValue
                self.isLoading = false
            }
        }
        
        healthStore.execute(query)
        print("📊 HealthKit query executed")
    }
}

// MARK: - SwiftUI Extension for RefreshControl

private extension View {
    func refreshControl(action: @escaping () async -> Void) -> some View {
        self.modifier(RefreshControlModifier(action: action))
    }
}

private struct RefreshControlModifier: ViewModifier {
    let action: () async -> Void
    
    func body(content: Content) -> some View {
        content
            .overlay(
                GeometryReader { _ in
                    Color.clear
                }
            )
    }
}
