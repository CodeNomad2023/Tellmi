//
//  FirebaseService.swift
//  Tellmi
//
//  Firebase wrapper for auth, feature requests, and telemetry.
//

import Foundation
import Combine
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore

@MainActor
class FirebaseService: ObservableObject {
    static let shared = FirebaseService()
    
    @Published var isInitialized = false
    @Published var currentUserId: String?
    
    private var db: Firestore?
    
    // Privacy preferences
    private var analyticsEnabled: Bool {
        UserDefaults.standard.object(forKey: "privacy.analytics") as? Bool ?? true
    }
    
    private init() {}
    
    // MARK: - Initialization
    
    func initialize() {
        guard !isInitialized else {
            print("🔥 Firebase already initialized")
            return
        }
        
        FirebaseApp.configure()
        db = Firestore.firestore()
        isInitialized = true
        
        print("🔥 Firebase initialized")
        
        // Check if already signed in
        if let user = Auth.auth().currentUser {
            currentUserId = user.uid
            print("🔥 Already signed in: \(user.uid)")
        }
    }
    
    // MARK: - Authentication
    
    func signInAnonymously() async throws {
        guard isInitialized else {
            throw FirebaseError.notInitialized
        }
        
        do {
            let result = try await Auth.auth().signInAnonymously()
            currentUserId = result.user.uid
            print("🔐 Signed in anonymously: \(result.user.uid)")
        } catch {
            print("❌ Anonymous sign-in failed: \(error)")
            throw FirebaseError.authFailed(underlying: error)
        }
    }
    
    // MARK: - Feature Requests
    
    func logFeatureRequest(
        feature: String,
        category: String,
        userMessage: String,
        context: [String: Any] = [:]
    ) async throws {
        // Check privacy preference
        guard analyticsEnabled else {
            print("🔥 Analytics disabled, skipping feature request log")
            return
        }
        
        guard let userId = currentUserId else {
            print("⚠️ No user ID, skipping feature request log")
            return
        }
        
        guard let db = db else {
            throw FirebaseError.notInitialized
        }
        
        let timestamp = Timestamp(date: Date())
        
        // Log user's individual request
        let userRequestRef = db.collection("user_requests")
            .document(userId)
            .collection("requests")
            .document()
        
        let requestData: [String: Any] = [
            "feature": feature,
            "category": category,
            "message": userMessage,
            "timestamp": timestamp,
            "notified": false,
            "context": context
        ]
        
        print("🔥 Writing user request to: user_requests/\(userId)/requests/\(userRequestRef.documentID)")
        print("🔥 Request data: feature=\(feature), category=\(category)")
        
        try await userRequestRef.setData(requestData)
        
        print("🔥 ✅ User request written successfully!")
        
        // Increment global demand count
        let featureRef = db.collection("feature_requests").document(feature)
        
        try await featureRef.setData([
            "requestCount": FieldValue.increment(Int64(1)),
            "category": category,
            "lastRequested": timestamp,
            "firstRequested": FieldValue.serverTimestamp()
        ], merge: true)
        
        print("✅ Feature request logged: \(feature) (demand++)")
    }
    
    func getFeatureRequestCount(feature: String) async throws -> Int {
        guard let db = db else {
            throw FirebaseError.notInitialized
        }
        
        let featureRef = db.collection("feature_requests").document(feature)
        let snapshot = try await featureRef.getDocument()
        
        if let data = snapshot.data(),
           let count = data["requestCount"] as? Int {
            return count
        }
        
        return 0
    }
    
    func getUserRequests() async throws -> [FeatureRequest] {
        guard let userId = currentUserId else {
            return []
        }
        
        guard let db = db else {
            throw FirebaseError.notInitialized
        }
        
        let requestsRef = db.collection("user_requests")
            .document(userId)
            .collection("requests")
            .order(by: "timestamp", descending: true)
        
        let snapshot = try await requestsRef.getDocuments()
        
        return snapshot.documents.compactMap { doc in
            guard let feature = doc.data()["feature"] as? String,
                  let category = doc.data()["category"] as? String,
                  let message = doc.data()["message"] as? String,
                  let timestamp = doc.data()["timestamp"] as? Timestamp,
                  let notified = doc.data()["notified"] as? Bool else {
                return nil
            }
            
            return FeatureRequest(
                id: doc.documentID,
                feature: feature,
                category: category,
                message: message,
                timestamp: timestamp.dateValue(),
                notified: notified
            )
        }
    }
    
    // MARK: - Telemetry (Opt-In)
    
    func trackEvent(name: String, properties: [String: Any] = [:]) async {
        guard let userId = currentUserId else {
            print("⚠️ No user ID, skipping telemetry")
            return
        }
        
        // Check if telemetry is enabled
        let telemetryEnabled = UserDefaults.standard.bool(forKey: "telemetry.enabled")
        guard telemetryEnabled else {
            print("⏭️ Telemetry disabled, skipping event: \(name)")
            return
        }
        
        guard let db = db else {
            print("❌ Firestore not initialized")
            return
        }
        
        // Use flat collection for telemetry events
        let eventRef = db.collection("telemetry_events").document()
        
        var eventData = properties
        eventData["userId"] = userId
        eventData["event"] = name
        eventData["timestamp"] = Timestamp(date: Date())
        
        do {
            try await eventRef.setData(eventData)
            print("📊 Event tracked: \(name)")
        } catch {
            print("❌ Failed to track event: \(error)")
        }
    }
    
    // MARK: - Stats (Public)
    
    func getGlobalStats() async throws -> GlobalStats {
        guard let db = db else {
            throw FirebaseError.notInitialized
        }
        
        let statsRef = db.collection("stats").document("global")
        let snapshot = try await statsRef.getDocument()
        
        guard let data = snapshot.data() else {
            return GlobalStats()  // Return empty stats if none exist
        }
        
        return GlobalStats(
            panelsCreated: data["panelsCreated"] as? Int ?? 0,
            insightsDelivered: data["insightsDelivered"] as? Int ?? 0,
            activeUsers: data["activeUsers"] as? Int ?? 0,
            featureRequests: data["featureRequests"] as? Int ?? 0
        )
    }
}

// MARK: - Models

struct FeatureRequest: Identifiable, Codable {
    let id: String
    let feature: String
    let category: String
    let message: String
    let timestamp: Date
    let notified: Bool
}

struct GlobalStats: Codable {
    var panelsCreated: Int = 0
    var insightsDelivered: Int = 0
    var activeUsers: Int = 0
    var featureRequests: Int = 0
}

// MARK: - Errors

enum FirebaseError: Error, LocalizedError {
    case notInitialized
    case authFailed(underlying: Error)
    case requestFailed(underlying: Error)
    
    var errorDescription: String? {
        switch self {
        case .notInitialized:
            return "Firebase not initialized"
        case .authFailed(let error):
            return "Authentication failed: \(error.localizedDescription)"
        case .requestFailed(let error):
            return "Request failed: \(error.localizedDescription)"
        }
    }
}
