//
//  FeatureRequestManager.swift
//  Tellmi
//
//  Manages user feature requests and notifications
//

import Foundation
import Combine
import UserNotifications

@MainActor
class FeatureRequestManager: ObservableObject {
    static let shared = FeatureRequestManager()
    
    @Published var requests: [UserFeatureRequest] = []
    
    private let storageKey = "com.tellmi.feature_requests"
    private let defaults = UserDefaults.standard
    
    private init() {
        loadRequests()
        checkForNewlyAvailableFeatures()
    }
    
    // MARK: - Request Management
    
    func addRequest(featureName: String, userPrompt: String) {
        // Check if already requested
        if requests.contains(where: { $0.featureName.lowercased() == featureName.lowercased() && $0.status != .dismissed }) {
            print("📋 Feature request already exists: \(featureName)")
            return
        }
        
        let request = UserFeatureRequest(
            featureName: featureName,
            userPrompt: userPrompt
        )
        
        requests.append(request)
        saveRequests()
        
        print("📋 Added feature request: \(featureName)")
        
        // Note: Firebase logging handled in ChatViewModel via executeCapabilityGap
    }
    
    func dismissRequest(_ requestId: UUID) {
        if let index = requests.firstIndex(where: { $0.id == requestId }) {
            requests[index].status = .dismissed
            saveRequests()
            print("📋 Dismissed feature request: \(requests[index].featureName)")
        }
    }
    
    func markAsAvailable(_ requestId: UUID) {
        if let index = requests.firstIndex(where: { $0.id == requestId }) {
            requests[index].status = .available
            requests[index].availableSince = Date()
            saveRequests()
            
            // Send notification
            Task {
                await notifyFeatureAvailable(requests[index])
            }
            
            print("📋 Marked as available: \(requests[index].featureName)")
        }
    }
    
    // MARK: - Persistence
    
    private func loadRequests() {
        if let data = defaults.data(forKey: storageKey),
           let decoded = try? JSONDecoder().decode([UserFeatureRequest].self, from: data) {
            requests = decoded
            print("📋 Loaded \(requests.count) feature requests")
        }
    }
    
    private func saveRequests() {
        if let encoded = try? JSONEncoder().encode(requests) {
            defaults.set(encoded, forKey: storageKey)
            print("📋 Saved \(requests.count) feature requests")
        }
    }
    
    // MARK: - Notifications
    
    private func notifyFeatureAvailable(_ request: UserFeatureRequest) async {
        let content = UNMutableNotificationContent()
        content.title = "🎉 Feature Available!"
        content.body = "\(request.featureName) is now available in Tellmi! (You requested this \(request.displayTimestamp))"
        content.sound = .default
        content.badge = 1
        
        let notificationRequest = UNNotificationRequest(
            identifier: "tellmi.feature_available.\(request.id.uuidString)",
            content: content,
            trigger: nil  // Deliver immediately
        )
        
        do {
            try await UNUserNotificationCenter.current().add(notificationRequest)
            
            // Mark as notified
            if let index = requests.firstIndex(where: { $0.id == request.id }) {
                requests[index].notified = true
                saveRequests()
            }
            
            print("📋 Sent notification for: \(request.featureName)")
        } catch {
            print("📋 Failed to send notification: \(error)")
        }
    }
    
    // MARK: - Auto-Detection
    
    private func checkForNewlyAvailableFeatures() {
        // Check pending requests against available applets/capabilities
        let availableApplets = Array(TellmiPlatform.shared.registeredApplets.values)
        
        for request in requests where request.status == .pending {
            // Simple name matching (can be improved)
            let featureNameLower = request.featureName.lowercased()
            
            if availableApplets.contains(where: { $0.name.lowercased().contains(featureNameLower) }) {
                markAsAvailable(request.id)
            }
        }
    }
}
