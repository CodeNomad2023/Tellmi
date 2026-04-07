//
//  CrossAppletDataStore.swift
//  Tellmi
//
//  Shared data namespace with pub/sub for cross-applet panel communication.
//  This is the MOAT - network effects through data sharing.
//

import Foundation

@MainActor
final class CrossAppletDataStore {
    
    // Storage: namespace → data
    private var storage: [String: Data] = [:]
    
    // Metadata: namespace → write timestamp
    private var timestamps: [String: Date] = [:]
    
    // Subscriptions: namespace → [subscriptionId → handler]
    private var subscriptions: [String: [UUID: (Data) -> Void]] = [:]
    
    init() {
        print("📦 CrossAppletDataStore initialized")
        print("📦 Ready for cross-panel communication")
    }
    
    // MARK: - Write
    
    func write(namespace: String, data: Codable, appletId: String) async throws {
        print("📦 Write - namespace: \(namespace), applet: \(appletId)")
        
        // Encode data
        let encoded = try JSONEncoder().encode(data)
        
        // Store
        storage[namespace] = encoded
        timestamps[namespace] = Date()
        
        print("📦   Data size: \(encoded.count) bytes")
        
        // Notify subscribers
        notifySubscribers(namespace: namespace, data: encoded)
    }
    
    // MARK: - Read
    
    func read<T: Codable>(namespace: String, as type: T.Type, requestingApplet: String) async throws -> T? {
        print("📦 Read - namespace: \(namespace), applet: \(requestingApplet)")
        
        // Check permission
        let hasPermission = TellmiPlatform.shared.permissionManager.hasPermission(
            appletId: requestingApplet,
            namespace: namespace
        )
        
        guard hasPermission else {
            print("📦   ❌ Permission denied")
            throw PlatformError.permissionDenied(requestingApplet, namespace)
        }
        
        // Get data
        guard let data = storage[namespace] else {
            print("📦   No data found")
            return nil
        }
        
        // Decode
        let decoded = try JSONDecoder().decode(T.self, from: data)
        print("📦   ✅ Data retrieved (\(data.count) bytes)")
        
        return decoded
    }
    
    // MARK: - Subscribe
    
    func subscribe(to namespace: String, handler: @escaping (Data) -> Void) -> UUID {
        let subscriptionId = UUID()
        print("📦 Subscribe - namespace: \(namespace), id: \(subscriptionId)")
        
        if subscriptions[namespace] == nil {
            subscriptions[namespace] = [:]
        }
        
        subscriptions[namespace]?[subscriptionId] = handler
        
        // If data already exists, notify immediately
        if let existingData = storage[namespace] {
            print("📦   Sending existing data immediately")
            handler(existingData)
        }
        
        return subscriptionId
    }
    
    func unsubscribe(subscriptionId: UUID) {
        print("📦 Unsubscribe - id: \(subscriptionId)")
        
        for (namespace, var subs) in subscriptions {
            if subs.removeValue(forKey: subscriptionId) != nil {
                subscriptions[namespace] = subs
                print("📦   Removed from namespace: \(namespace)")
                break
            }
        }
    }
    
    // MARK: - Query (Advanced)
    
    func getAllNamespaces() -> [String] {
        Array(storage.keys)
    }
    
    func getNamespaceInfo(_ namespace: String) -> (exists: Bool, size: Int, timestamp: Date?) {
        let exists = storage[namespace] != nil
        let size = storage[namespace]?.count ?? 0
        let timestamp = timestamps[namespace]
        return (exists, size, timestamp)
    }
    
    func clear(namespace: String) {
        print("📦 Clear - namespace: \(namespace)")
        storage.removeValue(forKey: namespace)
        timestamps.removeValue(forKey: namespace)
        subscriptions.removeValue(forKey: namespace)
    }
    
    func clearAll() {
        print("📦 Clear all namespaces")
        storage.removeAll()
        timestamps.removeAll()
        subscriptions.removeAll()
    }
    
    // MARK: - Private
    
    private func notifySubscribers(namespace: String, data: Data) {
        guard let handlers = subscriptions[namespace] else {
            print("📦   No subscribers for \(namespace)")
            return
        }
        
        print("📦   Notifying \(handlers.count) subscriber(s) for namespace: \(namespace)")
        
        for (subscriptionId, handler) in handlers {
            print("📦     → Notifying subscription: \(subscriptionId)")
            handler(data)
        }
    }
}

// MARK: - Helper Types

struct AppletDataWrapper<T: Codable>: Codable {
    let appletId: String
    let timestamp: Date
    let data: T
}

extension CrossAppletDataStore {
    // Convenience method for wrapped writes (includes metadata)
    func writeWrapped<T: Codable>(namespace: String, data: T, appletId: String) async throws {
        let wrapped = AppletDataWrapper(appletId: appletId, timestamp: Date(), data: data)
        try await write(namespace: namespace, data: wrapped, appletId: appletId)
    }
    
    // Convenience method for wrapped reads
    func readWrapped<T: Codable>(namespace: String, as type: T.Type, requestingApplet: String) async throws -> AppletDataWrapper<T>? {
        try await read(namespace: namespace, as: AppletDataWrapper<T>.self, requestingApplet: requestingApplet)
    }
}
