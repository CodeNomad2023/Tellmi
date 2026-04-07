//
//  IntelligenceEngine.swift
//  Tellmi
//
//  Proactive intelligence system analyzing cross-applet data.
//  Patent Claim 12: Conflict detection, trend analysis, correlation, prediction, orchestration.
//
//  Created: 2026-03-29
//

import Foundation
import Combine

@MainActor
class IntelligenceEngine: ObservableObject {
    static let shared = IntelligenceEngine()
    
    // Published state for UI
    @Published var activeInsights: [IntelligenceInsight] = []
    @Published var recentConflicts: [ResourceConflict] = []
    @Published var detectedTrends: [DataTrend] = []
    @Published var detectedCorrelations: [DataCorrelation] = []
    @Published var generatedPredictions: [DataPrediction] = []
    
    // Subscriptions to all applet data
    private var dataSubscriptions: [UUID] = []
    
    // Historical data storage for trend analysis
    private var historicalData: [String: [HistoricalDataPoint]] = [:]
    
    // User response tracking for learning
    private var userResponses: [InsightResponse] = []
    
    // Public computed properties for stats
    var dataSourceCount: Int {
        return historicalData.keys.count
    }
    
    var acceptedInsightCount: Int {
        return userResponses.filter { $0.action == .accepted }.count
    }
    
    private init() {
        print("🧠 IntelligenceEngine initialized")
    }
    
    // MARK: - Activation
    
    func start() {
        print("🧠 Starting intelligence engine...")
        subscribeToAllNamespaces()
        print("🧠 Intelligence engine active")
    }
    
    func stop() {
        print("🧠 Stopping intelligence engine...")
        for subscriptionId in dataSubscriptions {
            TellmiPlatform.shared.dataStore.unsubscribe(subscriptionId: subscriptionId)
        }
        dataSubscriptions.removeAll()
        print("🧠 Intelligence engine stopped")
    }
    
    // MARK: - Subscribe to All Data
    
    private func subscribeToAllNamespaces() {
        let namespaces = TellmiPlatform.shared.dataStore.getAllNamespaces()
        
        print("🧠 Found \(namespaces.count) namespace(s) to monitor")
        
        if namespaces.isEmpty {
            print("🧠 ⚠️ No namespaces found - will subscribe when data appears")
            // Subscribe to common namespaces proactively
            let commonNamespaces = [
                "calendar.events",
                "meals.weekly",
                "tasks.list",
                "email.inbox",
                "water.daily",
                "steps.daily",
                "health.steps"
            ]
            
            for namespace in commonNamespaces {
                let subscriptionId = TellmiPlatform.shared.dataStore.subscribe(to: namespace) { [weak self] data in
                    Task { @MainActor in
                        await self?.analyzeDataChange(namespace: namespace, data: data)
                    }
                }
                dataSubscriptions.append(subscriptionId)
                print("🧠 Subscribed to (proactive): \(namespace)")
            }
        } else {
            for namespace in namespaces {
                let subscriptionId = TellmiPlatform.shared.dataStore.subscribe(to: namespace) { [weak self] data in
                    Task { @MainActor in
                        await self?.analyzeDataChange(namespace: namespace, data: data)
                    }
                }
                dataSubscriptions.append(subscriptionId)
                print("🧠 Subscribed to: \(namespace)")
            }
        }
    }
    
    // MARK: - Data Analysis Entry Point
    
    private func analyzeDataChange(namespace: String, data: Data) async {
        print("🧠 Analyzing data change in: \(namespace)")
        
        // Store historical data
        storeHistoricalData(namespace: namespace, data: data)
        
        // Run all analysis subsystems
        await detectConflicts(namespace: namespace, data: data)
        await analyzeTrends(namespace: namespace)
        await discoverCorrelations(namespace: namespace)
        await generatePredictions(namespace: namespace)
    }
    
    // MARK: - Subsystem 1: Conflict Detection
    
    private func detectConflicts(namespace: String, data: Data) async {
        print("🧠 [Conflict Detection] Analyzing: \(namespace)")
        
        // Calendar events vs other commitments
        if namespace == "calendar.events" {
            await detectCalendarConflicts(data: data)
        }
        
        // Meal prep vs calendar
        if namespace == "meals.weekly" {
            await detectMealPrepConflicts(data: data)
        }
        
        // Budget conflicts
        if namespace.contains("budget") || namespace.contains("expense") {
            await detectBudgetConflicts(data: data)
        }
    }
    
    private func detectCalendarConflicts(data: Data) async {
        print("🧠 [Conflict] Parsing calendar events...")
        
        // Parse calendar events
        guard let calendarData = try? JSONDecoder().decode(CalendarBridgeData.self, from: data) else {
            print("🧠 [Conflict] Could not decode calendar data")
            return
        }
        
        print("🧠 [Conflict] Found \(calendarData.events.count) event(s)")
        
        // Check for overlapping events within calendar
        let conflicts = detectTimeOverlaps(events: calendarData.events)
        
        // Also check for multi-event and preparation conflicts with this same data
        await detectMultiEventConflicts(events: calendarData.events)
        await detectPreparationConflicts(events: calendarData.events)
        
        for conflict in conflicts {
            print("🧠 [Conflict] ⚠️ REAL conflict found: \(conflict.event1.title) overlaps \(conflict.event2.title)")
            
            let resourceConflict = ResourceConflict(
                id: UUID(),
                type: .timeOverlap,
                severity: calculateSeverity(conflict: conflict),
                description: "\(conflict.event1.title) at \(formatTime(conflict.event1.startDate)) overlaps with \(conflict.event2.title)",
                affectedApplets: ["calendar"],
                suggestedResolutions: [
                    "Reschedule \(conflict.event2.title)",
                    "Decline one of the meetings",
                    "Check if times can be adjusted"
                ],
                detectedAt: Date()
            )
            
            recentConflicts.append(resourceConflict)
            
            let insight = IntelligenceInsight(
                id: UUID(),
                type: .conflict,
                title: "⚠️ Schedule Conflict",
                message: resourceConflict.description,
                confidence: 0.95,
                actionable: true,
                suggestedActions: resourceConflict.suggestedResolutions,
                relatedApplets: resourceConflict.affectedApplets,
                timestamp: Date()
            )
            
            activeInsights.append(insight)
            print("🧠 [Conflict] Insight created for real conflict")
        }
        
        if conflicts.isEmpty {
            print("🧠 [Conflict] ✅ No conflicts found")
        }
    }
    
    private func detectTimeOverlaps(events: [CalendarEventBridge]) -> [(event1: CalendarEventBridge, event2: CalendarEventBridge)] {
        var conflicts: [(CalendarEventBridge, CalendarEventBridge)] = []
        
        // Compare each event with every other event
        for i in 0..<events.count {
            for j in (i+1)..<events.count {
                let event1 = events[i]
                let event2 = events[j]
                
                // Check if events are on the same day
                if Calendar.current.isDate(event1.startDate, inSameDayAs: event2.startDate) {
                    // Check if they're within 2 hours of each other (likely conflict)
                    let timeDifference = abs(event1.startDate.timeIntervalSince(event2.startDate))
                    if timeDifference < 2 * 60 * 60 { // 2 hours
                        conflicts.append((event1, event2))
                    }
                }
            }
        }
        
        return conflicts
    }
    
    private func calculateSeverity(conflict: (event1: CalendarEventBridge, event2: CalendarEventBridge)) -> ResourceConflict.ConflictSeverity {
        let timeDifference = abs(conflict.event1.startDate.timeIntervalSince(conflict.event2.startDate))
        
        if timeDifference < 15 * 60 { // Within 15 minutes
            return .critical
        } else if timeDifference < 30 * 60 { // Within 30 minutes
            return .high
        } else if timeDifference < 60 * 60 { // Within 1 hour
            return .medium
        } else {
            return .low
        }
    }
    
    private func formatTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        formatter.dateStyle = .none
        return formatter.string(from: date)
    }
    
    private func detectMealPrepConflicts(data: Data) async {
        // Check against calendar events
        // TODO: Replace with proper calendar data structure
        print("🧠 [Conflict] Checking meal prep vs calendar events...")
        // TODO: Implement conflict detection logic
    }
    
    private func detectBudgetConflicts(data: Data) async {
        print("🧠 [Conflict] Checking budget conflicts...")
        // TODO: Implement budget conflict detection
    }
    
    /// Detects multiple overlapping events (triple-booking)
    private func detectMultiEventConflicts(events: [CalendarEventBridge]) async {
        print("🧠 [Conflict] Checking for multi-event overlaps...")
        
        // Group events by similar start times (within 30 minutes)
        let sortedEvents = events.sorted { $0.startDate < $1.startDate }
        
        var i = 0
        while i < sortedEvents.count {
            let currentEvent = sortedEvents[i]
            var simultaneousEvents = [currentEvent]
            
            // Find all events starting within 30 minutes
            var j = i + 1
            while j < sortedEvents.count {
                let nextEvent = sortedEvents[j]
                let timeDiff = abs(nextEvent.startDate.timeIntervalSince(currentEvent.startDate))
                
                if timeDiff < 30 * 60 {
                    simultaneousEvents.append(nextEvent)
                    j += 1
                } else {
                    break
                }
            }
            
            // If 3+ events at similar time, flag conflict
            if simultaneousEvents.count >= 3 {
                let eventTitles = simultaneousEvents.map { $0.title }.joined(separator: ", ")
                
                print("🧠 [Conflict] ⚠️ CRITICAL: \(simultaneousEvents.count) overlapping events!")
                
                let resourceConflict = ResourceConflict(
                    id: UUID(),
                    type: .multipleOverlaps,
                    severity: .critical,
                    description: "You're \(simultaneousEvents.count)x booked at \(formatTime(currentEvent.startDate)): \(eventTitles)",
                    affectedApplets: ["calendar"],
                    suggestedResolutions: [
                        "Decline one meeting",
                        "Reschedule to different times",
                        "Delegate one commitment"
                    ],
                    detectedAt: Date()
                )
                
                recentConflicts.append(resourceConflict)
                
                let insight = IntelligenceInsight(
                    id: UUID(),
                    type: .conflict,
                    title: "🚨 Multiple Overlapping Events",
                    message: resourceConflict.description,
                    confidence: 0.99,
                    actionable: true,
                    suggestedActions: resourceConflict.suggestedResolutions,
                    relatedApplets: resourceConflict.affectedApplets,
                    timestamp: Date()
                )
                
                activeInsights.append(insight)
            }
            
            i = j > i ? j : i + 1
        }
    }
    
    /// Detects insufficient buffer time between meetings
    private func detectPreparationConflicts(events: [CalendarEventBridge]) async {
        print("🧠 [Conflict] Checking for preparation time conflicts...")
        
        let sortedEvents = events.sorted { $0.startDate < $1.startDate }
        
        // Check for back-to-back events (within 15 minutes)
        for i in 0..<sortedEvents.count - 1 {
            let current = sortedEvents[i]
            let next = sortedEvents[i + 1]
            
            let gap = next.startDate.timeIntervalSince(current.startDate)
            let gapMinutes = Int(gap / 60)
            
            if gap < 15 * 60 && gap > 0 {
                let severity: ResourceConflict.ConflictSeverity = gap < 5 * 60 ? .high : .medium
                
                print("🧠 [Conflict] ⚠️ Only \(gapMinutes) min between '\(current.title)' and '\(next.title)'")
                
                let resourceConflict = ResourceConflict(
                    id: UUID(),
                    type: .insufficientBuffer,
                    severity: severity,
                    description: "Only \(gapMinutes) minutes between '\(current.title)' and '\(next.title)'",
                    affectedApplets: ["calendar"],
                    suggestedResolutions: [
                        "Add 15-minute buffer",
                        "Reschedule \(next.title)",
                        "Allow extra time"
                    ],
                    detectedAt: Date()
                )
                
                recentConflicts.append(resourceConflict)
                
                let insight = IntelligenceInsight(
                    id: UUID(),
                    type: .conflict,
                    title: "⚠️ No Break Between Meetings",
                    message: resourceConflict.description,
                    confidence: 0.85,
                    actionable: true,
                    suggestedActions: resourceConflict.suggestedResolutions,
                    relatedApplets: resourceConflict.affectedApplets,
                    timestamp: Date()
                )
                
                activeInsights.append(insight)
            }
        }
    }
    
    // MARK: - Subsystem 2: Trend Analysis
    
    private func analyzeTrends(namespace: String) async {
        print("🧠 [Trend Analysis] Analyzing: \(namespace)")
        
        guard let history = historicalData[namespace], history.count >= 7 else {
            print("🧠 [Trend] Insufficient data (need 7+ days)")
            return
        }
        
        // Calculate 7-day rolling average
        let recentValues = history.suffix(7).compactMap { $0.numericValue }
        guard !recentValues.isEmpty else {
            print("🧠 [Trend] ⚠️ No numeric values in recent 7 days")
            return
        }
        
        let recentAverage = recentValues.reduce(0, +) / Double(recentValues.count)
        print("🧠 [Trend] Recent 7 days: \(recentValues.count) values, avg: \(String(format: "%.1f", recentAverage))")
        
        // Calculate previous 7-day average
        guard history.count >= 14 else {
            print("🧠 [Trend] Need 14+ days for comparison (have \(history.count))")
            return
        }
        let previousValues = history.dropLast(7).suffix(7).compactMap { $0.numericValue }
        guard !previousValues.isEmpty else {
            print("🧠 [Trend] ⚠️ No numeric values in previous 7 days")
            return
        }
        
        let previousAverage = previousValues.reduce(0, +) / Double(previousValues.count)
        print("🧠 [Trend] Previous 7 days: \(previousValues.count) values, avg: \(String(format: "%.1f", previousAverage))")
        
        // Detect significant change (>20% for MVP testing, will tune later)
        let percentChange = ((recentAverage - previousAverage) / previousAverage) * 100
        print("🧠 [Trend] Change: \(String(format: "%.1f", percentChange))% (threshold: 20%)")
        
        if abs(percentChange) > 20 {
            print("🧠 [Trend] 📈 Trend detected: \(String(format: "%.1f", percentChange))% change")
            let direction: DataTrend.TrendDirection = percentChange > 0 ? .increasing : .decreasing
            
            let trend = DataTrend(
                id: UUID(),
                namespace: namespace,
                direction: direction,
                magnitude: abs(percentChange),
                description: generateTrendDescription(namespace: namespace, change: percentChange),
                detectedAt: Date()
            )
            
            detectedTrends.append(trend)
            
            let insight = IntelligenceInsight(
                id: UUID(),
                type: .trend,
                title: "Significant Trend Detected",
                message: trend.description,
                confidence: 0.85,
                actionable: true,
                suggestedActions: ["Review pattern", "Set up alerts", "Adjust goals"],
                relatedApplets: [namespace.components(separatedBy: ".").first ?? "unknown"],
                timestamp: Date()
            )
            
            activeInsights.append(insight)
        } else {
            print("🧠 [Trend] ⚠️ Change (\(String(format: "%.1f", abs(percentChange)))%) below 20% threshold")
        }
    }
    
    private func generateTrendDescription(namespace: String, change: Double) -> String {
        let direction = change > 0 ? "increased" : "decreased"
        let magnitude = String(format: "%.0f%%", abs(change))
        
        switch namespace {
        case let ns where ns.contains("water"):
            return "Your water intake has \(direction) by \(magnitude) over the past week"
        case let ns where ns.contains("steps"):
            return "Your step count has \(direction) by \(magnitude) over the past week"
        case let ns where ns.contains("mood"):
            return "Your mood ratings have \(direction) by \(magnitude) over the past week"
        default:
            return "Activity in \(namespace) has \(direction) by \(magnitude)"
        }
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
        case let ns where ns.contains("calories"):
            return "Calorie Intake"
        case let ns where ns.contains("exercise"):
            return "Exercise"
        default:
            return namespace.replacingOccurrences(of: ".", with: " ").capitalized
        }
    }
    
    // MARK: - Subsystem 3: Correlation Discovery
    
    private func discoverCorrelations(namespace: String) async {
        print("🧠 [Correlation] Analyzing relationships for: \(namespace)")
        
        // Get historical data for current namespace
        guard let currentHistory = historicalData[namespace], currentHistory.count >= 7 else {
            print("🧠 [Correlation] Insufficient data (need 7+ days)")
            return
        }
        
        let currentValues = currentHistory.compactMap { $0.numericValue }
        guard !currentValues.isEmpty else {
            print("🧠 [Correlation] ⚠️ No numeric values in current namespace")
            return
        }
        
        // Compare with all other namespaces
        for (otherNamespace, otherHistory) in historicalData {
            guard otherNamespace != namespace else { continue }
            guard otherHistory.count >= 7 else { continue }
            
            let otherValues = otherHistory.compactMap { $0.numericValue }
            guard !otherValues.isEmpty else { continue }
            
            // Need overlapping time periods
            let minCount = min(currentValues.count, otherValues.count)
            guard minCount >= 7 else { continue }
            
            let current = Array(currentValues.suffix(minCount))
            let other = Array(otherValues.suffix(minCount))
            
            // Calculate Pearson correlation coefficient
            if let coefficient = pearsonCorrelation(x: current, y: other) {
                print("🧠 [Correlation] \(namespace) vs \(otherNamespace): r = \(String(format: "%.3f", coefficient))")
                
                // Detect strong correlations (|r| > 0.7)
                if abs(coefficient) > 0.7 {
                    print("🧠 [Correlation] 🔗 Strong correlation detected!")
                    
                    let strength = correlationStrength(abs(coefficient))
                    let direction: DataCorrelation.CorrelationDirection = coefficient > 0 ? .positive : .negative
                    
                    let correlation = DataCorrelation(
                        id: UUID(),
                        namespace1: namespace,
                        namespace2: otherNamespace,
                        coefficient: coefficient,
                        strength: strength,
                        direction: direction,
                        description: generateCorrelationDescription(
                            namespace1: namespace,
                            namespace2: otherNamespace,
                            coefficient: coefficient
                        ),
                        detectedAt: Date()
                    )
                    
                    // Check if already detected (avoid duplicates)
                    let alreadyExists = detectedCorrelations.contains { existing in
                        (existing.namespace1 == namespace && existing.namespace2 == otherNamespace) ||
                        (existing.namespace1 == otherNamespace && existing.namespace2 == namespace)
                    }
                    
                    if !alreadyExists {
                        detectedCorrelations.append(correlation)
                        
                        let insight = IntelligenceInsight(
                            id: UUID(),
                            type: .correlation,
                            title: "Data Correlation Discovered",
                            message: correlation.description,
                            confidence: min(0.95, 0.5 + abs(coefficient) * 0.5), // Higher r = higher confidence
                            actionable: true,
                            suggestedActions: generateCorrelationActions(namespace1: namespace, namespace2: otherNamespace, direction: direction),
                            relatedApplets: [
                                namespace.components(separatedBy: ".").first ?? "unknown",
                                otherNamespace.components(separatedBy: ".").first ?? "unknown"
                            ],
                            timestamp: Date()
                        )
                        
                        activeInsights.append(insight)
                    }
                }
            }
        }
    }
    
    private func pearsonCorrelation(x: [Double], y: [Double]) -> Double? {
        guard x.count == y.count, x.count > 1 else { return nil }
        
        let n = Double(x.count)
        let sumX = x.reduce(0, +)
        let sumY = y.reduce(0, +)
        let sumXY = zip(x, y).map(*).reduce(0, +)
        let sumX2 = x.map { $0 * $0 }.reduce(0, +)
        let sumY2 = y.map { $0 * $0 }.reduce(0, +)
        
        let numerator = n * sumXY - sumX * sumY
        let denominator = sqrt((n * sumX2 - sumX * sumX) * (n * sumY2 - sumY * sumY))
        
        guard denominator != 0 else { return nil }
        
        return numerator / denominator
    }
    
    private func correlationStrength(_ absCoefficient: Double) -> DataCorrelation.CorrelationStrength {
        switch absCoefficient {
        case 0.9...1.0: return .veryStrong
        case 0.7..<0.9: return .strong
        case 0.5..<0.7: return .moderate
        default: return .weak
        }
    }
    
    private func generateCorrelationDescription(namespace1: String, namespace2: String, coefficient: Double) -> String {
        let name1 = friendlyName(for: namespace1)
        let name2 = friendlyName(for: namespace2)
        let direction = coefficient > 0 ? "increases with" : "decreases when"
        let strength = correlationStrength(abs(coefficient))
        
        var strengthText = ""
        switch strength {
        case .veryStrong: strengthText = "very strongly"
        case .strong: strengthText = "strongly"
        case .moderate: strengthText = "moderately"
        case .weak: strengthText = "weakly"
        }
        
        return "\(name1) \(strengthText) \(direction) \(name2) (r = \(String(format: "%.2f", coefficient)))"
    }
    
    private func generateCorrelationActions(namespace1: String, namespace2: String, direction: DataCorrelation.CorrelationDirection) -> [String] {
        let name1 = friendlyName(for: namespace1)
        let name2 = friendlyName(for: namespace2)
        
        if direction == .positive {
            return [
                "Track both metrics together",
                "Set synchronized goals",
                "Review when one changes"
            ]
        } else {
            return [
                "Monitor for negative patterns",
                "Balance \(name1) and \(name2)",
                "Set alerts for inverse changes"
            ]
        }
    }
    
    // MARK: - Subsystem 4: Prediction Engine
    
    private func generatePredictions(namespace: String) async {
        print("🧠 [Prediction] Generating forecasts for: \(namespace)")
        
        // Get historical data
        guard let history = historicalData[namespace], history.count >= 7 else {
            print("🧠 [Prediction] Insufficient data (need 7+ days)")
            return
        }
        
        let values = history.compactMap { $0.numericValue }
        guard values.count >= 7 else {
            print("🧠 [Prediction] ⚠️ No numeric values for prediction")
            return
        }
        
        // Use sequential day numbers (0, 1, 2, 3...) for regression
        // This avoids timestamp issues when data points are written rapidly
        let xValues = (0..<values.count).map { Double($0) }
        
        print("🧠 [Prediction] Data points: \(values.count), Values: \(values.map { String(format: "%.1f", $0) }.joined(separator: ", "))")
        
        guard let (slope, intercept) = linearRegression(x: Array(xValues.suffix(values.count)), y: values) else {
            print("🧠 [Prediction] ⚠️ Could not fit regression model")
            return
        }
        
        print("🧠 [Prediction] Linear model: y = \(String(format: "%.2f", slope))x + \(String(format: "%.2f", intercept))")
        
        // Generate 3-day prediction
        let lastX = xValues.last ?? 0
        let prediction3Days = slope * (lastX + 3) + intercept
        let prediction7Days = slope * (lastX + 7) + intercept
        
        let currentValue = values.last ?? 0
        
        // Prevent division by zero or near-zero values
        guard currentValue > 0.01 else {
            print("🧠 [Prediction] ⚠️ Current value too small for percentage calculation")
            return
        }
        
        let changePercent3 = ((prediction3Days - currentValue) / currentValue) * 100
        let changePercent7 = ((prediction7Days - currentValue) / currentValue) * 100
        
        print("🧠 [Prediction] Current: \(String(format: "%.1f", currentValue))")
        print("🧠 [Prediction] 3-day forecast: \(String(format: "%.1f", prediction3Days)) (\(String(format: "%+.1f", changePercent3))%)")
        print("🧠 [Prediction] 7-day forecast: \(String(format: "%.1f", prediction7Days)) (\(String(format: "%+.1f", changePercent7))%)")
        
        // Calculate confidence based on R² (how well the model fits)
        let rSquared = calculateRSquared(x: Array(xValues.suffix(values.count)), y: values, slope: slope, intercept: intercept)
        let confidence = min(0.95, max(0.5, rSquared))
        
        print("🧠 [Prediction] Model fit R²: \(String(format: "%.3f", rSquared)), Confidence: \(String(format: "%.0f", confidence * 100))%")
        
        // Generate insight if prediction is significant (>10% change)
        if abs(changePercent3) > 10 {
            let direction: DataPrediction.PredictionDirection = prediction3Days > currentValue ? .increasing : .decreasing
            
            let prediction = DataPrediction(
                id: UUID(),
                namespace: namespace,
                currentValue: currentValue,
                predictedValue: prediction3Days,
                predictionDate: Calendar.current.date(byAdding: .day, value: 3, to: Date()) ?? Date(),
                confidence: confidence,
                direction: direction,
                description: generatePredictionDescription(
                    namespace: namespace,
                    current: currentValue,
                    predicted: prediction3Days,
                    days: 3
                ),
                detectedAt: Date()
            )
            
            // Check if already predicted (avoid duplicates)
            let predictionExists = generatedPredictions.contains { existing in
                existing.namespace == namespace &&
                abs(existing.predictedValue - prediction3Days) < 5.0 // Wider tolerance
            }
            
            let insightExists = activeInsights.contains { existing in
                existing.type == .prediction &&
                existing.relatedApplets.contains(namespace.components(separatedBy: ".").first ?? "")
            }
            
            if !predictionExists && !insightExists {
                print("🧠 [Prediction] 📊 Significant change predicted!")
                generatedPredictions.append(prediction)
                
                let insight = IntelligenceInsight(
                    id: UUID(),
                    type: .prediction,
                    title: "Forecast: \(friendlyName(for: namespace))",
                    message: prediction.description,
                    confidence: confidence,
                    actionable: true,
                    suggestedActions: generatePredictionActions(
                        namespace: namespace,
                        direction: direction,
                        change: changePercent3
                    ),
                    relatedApplets: [namespace.components(separatedBy: ".").first ?? "unknown"],
                    timestamp: Date()
                )
                
                activeInsights.append(insight)
            }
        } else {
            print("🧠 [Prediction] Change (\(String(format: "%.1f", abs(changePercent3)))%) below 10% threshold")
        }
    }
    
    private func linearRegression(x: [Double], y: [Double]) -> (slope: Double, intercept: Double)? {
        guard x.count == y.count, x.count > 1 else { return nil }
        
        let n = Double(x.count)
        let sumX = x.reduce(0, +)
        let sumY = y.reduce(0, +)
        let sumXY = zip(x, y).map(*).reduce(0, +)
        let sumX2 = x.map { $0 * $0 }.reduce(0, +)
        
        let denominator = n * sumX2 - sumX * sumX
        guard denominator != 0 else { return nil }
        
        let slope = (n * sumXY - sumX * sumY) / denominator
        let intercept = (sumY - slope * sumX) / n
        
        return (slope, intercept)
    }
    
    private func calculateRSquared(x: [Double], y: [Double], slope: Double, intercept: Double) -> Double {
        guard x.count == y.count else { return 0 }
        
        let meanY = y.reduce(0, +) / Double(y.count)
        
        var ssTotal = 0.0
        var ssResidual = 0.0
        
        for i in 0..<x.count {
            let predicted = slope * x[i] + intercept
            ssTotal += pow(y[i] - meanY, 2)
            ssResidual += pow(y[i] - predicted, 2)
        }
        
        guard ssTotal > 0 else { return 0 }
        return 1.0 - (ssResidual / ssTotal)
    }
    
    private func generatePredictionDescription(namespace: String, current: Double, predicted: Double, days: Int) -> String {
        let name = friendlyName(for: namespace)
        let direction = predicted > current ? "increase" : "decrease"
        let change = abs(((predicted - current) / current) * 100)
        
        switch namespace {
        case let ns where ns.contains("water"):
            return "Your water intake is predicted to \(direction) by \(String(format: "%.0f", change))% over the next \(days) days (from \(String(format: "%.0f", current))oz to \(String(format: "%.0f", predicted))oz)"
        case let ns where ns.contains("steps"):
            return "Your step count is predicted to \(direction) by \(String(format: "%.0f", change))% over the next \(days) days (from \(String(format: "%.0f", current)) to \(String(format: "%.0f", predicted)) steps)"
        case let ns where ns.contains("mood"):
            return "Your mood ratings are predicted to \(direction) by \(String(format: "%.0f", change))% over the next \(days) days"
        default:
            return "\(name) is predicted to \(direction) by \(String(format: "%.0f", change))% over the next \(days) days"
        }
    }
    
    private func generatePredictionActions(namespace: String, direction: DataPrediction.PredictionDirection, change: Double) -> [String] {
        let name = friendlyName(for: namespace)
        
        if direction == .decreasing {
            return [
                "Set preventive goals now",
                "Review what's causing the decline",
                "Get alerts if trend continues"
            ]
        } else {
            return [
                "Keep up the momentum",
                "Set stretch goals",
                "Share your progress"
            ]
        }
    }
    
    // MARK: - Historical Data Storage
    
    private func storeHistoricalData(namespace: String, data: Data) {
        let dataPoint = HistoricalDataPoint(
            timestamp: Date(),
            data: data,
            numericValue: extractNumericValue(from: data)
        )
        
        if historicalData[namespace] == nil {
            historicalData[namespace] = []
        }
        
        historicalData[namespace]?.append(dataPoint)
        
        // Keep only last 30 days
        let thirtyDaysAgo = Date().addingTimeInterval(-30 * 24 * 60 * 60)
        historicalData[namespace]?.removeAll { $0.timestamp < thirtyDaysAgo }
        
        print("🧠 [History] Stored data point for \(namespace) (total: \(historicalData[namespace]?.count ?? 0))")
    }
    
    private func extractNumericValue(from data: Data) -> Double? {
        // Data might be base64-encoded JSON string
        var jsonData = data
        
        // Try to decode as base64 first
        if let base64String = String(data: data, encoding: .utf8),
           base64String.starts(with: "\""),
           let decodedData = Data(base64Encoded: base64String.trimmingCharacters(in: CharacterSet(charactersIn: "\""))) {
            jsonData = decodedData
        }
        
        // Try to decode as dictionary with numeric values
        guard let json = try? JSONSerialization.jsonObject(with: jsonData) as? [String: Any] else {
            return nil
        }
        
        // Common numeric field names (priority order)
        let numericFields = ["ounces", "count", "steps", "value", "amount", "total", "progress", "currentValue"]
        
        // Try known field names first
        for field in numericFields {
            if let doubleValue = json[field] as? Double {
                return doubleValue
            }
            if let intValue = json[field] as? Int {
                return Double(intValue)
            }
        }
        
        // Fallback: Find ANY numeric value (for unknown schemas)
        for (_, value) in json {
            if let doubleValue = value as? Double {
                return doubleValue
            }
            if let intValue = value as? Int {
                return Double(intValue)
            }
        }
        
        return nil
    }
    
    // MARK: - User Feedback
    
    func recordUserResponse(insightId: UUID, action: InsightAction) {
        let response = InsightResponse(
            insightId: insightId,
            action: action,
            timestamp: Date()
        )
        
        userResponses.append(response)
        
        print("🧠 [Learning] User \(action.rawValue) insight \(insightId)")
        
        // TODO: Update prediction models based on feedback
    }
}

// MARK: - Data Models

struct IntelligenceInsight: Identifiable, Codable {
    let id: UUID
    let type: InsightType
    let title: String
    let message: String
    let confidence: Double
    let actionable: Bool
    let suggestedActions: [String]
    let relatedApplets: [String]
    let timestamp: Date
    
    enum InsightType: String, Codable {
        case conflict
        case trend
        case correlation
        case prediction
        case orchestration
    }
}

struct ResourceConflict: Identifiable, Codable {
    let id: UUID
    let type: ConflictType
    let severity: ConflictSeverity
    let description: String
    let affectedApplets: [String]
    let suggestedResolutions: [String]
    let detectedAt: Date
    
    enum ConflictType: String, Codable {
        case timeOverlap
        case multipleOverlaps
        case insufficientBuffer
        case taskDuringEvent
        case budgetOverallocation
        case incompatibleCommitments
        case resourceContention
    }
    
    enum ConflictSeverity: String, Codable {
        case low, medium, high, critical
    }
}

struct DataTrend: Identifiable, Codable {
    let id: UUID
    let namespace: String
    let direction: TrendDirection
    let magnitude: Double
    let description: String
    let detectedAt: Date
    
    enum TrendDirection: String, Codable {
        case increasing, decreasing, stable, volatile
    }
}

struct DataCorrelation: Identifiable, Codable {
    let id: UUID
    let namespace1: String
    let namespace2: String
    let coefficient: Double // Pearson r (-1 to +1)
    let strength: CorrelationStrength
    let direction: CorrelationDirection
    let description: String
    let detectedAt: Date
    
    enum CorrelationStrength: String, Codable {
        case weak, moderate, strong, veryStrong
    }
    
    enum CorrelationDirection: String, Codable {
        case positive, negative
    }
}

struct DataPrediction: Identifiable, Codable {
    let id: UUID
    let namespace: String
    let currentValue: Double
    let predictedValue: Double
    let predictionDate: Date // When this value is predicted to occur
    let confidence: Double // 0.0 - 1.0
    let direction: PredictionDirection
    let description: String
    let detectedAt: Date
    
    enum PredictionDirection: String, Codable {
        case increasing, decreasing, stable
    }
}

struct HistoricalDataPoint {
    let timestamp: Date
    let data: Data
    let numericValue: Double?
}

struct InsightResponse {
    let insightId: UUID
    let action: InsightAction
    let timestamp: Date
}

enum InsightAction: String {
    case accepted
    case rejected
    case modified
    case dismissed
    case snoozed
}
