//
//  AppletPermissionManager.swift
//  Tellmi
//
//  Manages applet panel data access permissions.
//  Privacy-first: user controls which panels can access which data.
//

import Foundation

enum PermissionStatus: String, Codable {
    case notDetermined
    case granted
    case denied
}

@MainActor
final class AppletPermissionManager {
    
    // Storage: "appletId.namespace" → PermissionStatus
    private let userDefaults = UserDefaults.standard
    private let permissionsKey = "tellmi_applet_permissions"
    
    private var permissions: [String: PermissionStatus] = [:]
    
    init() {
        loadPermissions()
        print("🔐 AppletPermissionManager initialized")
        print("🔐 Loaded \(permissions.count) permission(s)")
    }
    
    // MARK: - Permission Management
    
    func requestPermission(appletId: String, namespace: String) async throws -> PermissionStatus {
        let key = permissionKey(appletId: appletId, namespace: namespace)
        
        // Check existing permission
        if let existing = permissions[key] {
            print("🔐 Permission already determined: \(appletId) → \(namespace): \(existing.rawValue)")
            return existing
        }
        
        // TODO: Show UI for user approval (Milestone 3A Day 2)
        // For now, auto-grant for testing
        print("🔐 Auto-granting permission (testing mode): \(appletId) → \(namespace)")
        grantPermission(appletId: appletId, namespace: namespace, granted: true)
        
        return .granted
    }
    
    func grantPermission(appletId: String, namespace: String, granted: Bool) {
        let key = permissionKey(appletId: appletId, namespace: namespace)
        let status: PermissionStatus = granted ? .granted : .denied
        
        print("🔐 Permission \(status.rawValue): \(appletId) → \(namespace)")
        
        permissions[key] = status
        savePermissions()
    }
    
    func revokePermission(appletId: String, namespace: String) {
        let key = permissionKey(appletId: appletId, namespace: namespace)
        
        print("🔐 Permission revoked: \(appletId) → \(namespace)")
        
        permissions[key] = .denied
        savePermissions()
    }
    
    func hasPermission(appletId: String, namespace: String) -> Bool {
        let key = permissionKey(appletId: appletId, namespace: namespace)
        let granted = permissions[key] == .granted
        
        if !granted {
            print("🔐 Permission check FAILED: \(appletId) → \(namespace)")
        }
        
        return granted
    }
    
    func getPermissionStatus(appletId: String, namespace: String) -> PermissionStatus {
        let key = permissionKey(appletId: appletId, namespace: namespace)
        return permissions[key] ?? .notDetermined
    }
    
    // MARK: - Bulk Operations
    
    func getPermissions(for appletId: String) -> [String: PermissionStatus] {
        let prefix = "\(appletId)."
        return permissions.filter { $0.key.hasPrefix(prefix) }
    }
    
    func revokeAllPermissions(for appletId: String) {
        let prefix = "\(appletId)."
        let keysToRevoke = permissions.keys.filter { $0.hasPrefix(prefix) }
        
        print("🔐 Revoking \(keysToRevoke.count) permission(s) for applet: \(appletId)")
        
        for key in keysToRevoke {
            permissions[key] = .denied
        }
        
        savePermissions()
    }
    
    func clearAllPermissions() {
        print("🔐 Clearing all permissions")
        permissions.removeAll()
        savePermissions()
    }
    
    // MARK: - Persistence
    
    private func savePermissions() {
        if let encoded = try? JSONEncoder().encode(permissions) {
            userDefaults.set(encoded, forKey: permissionsKey)
            print("🔐 Saved \(permissions.count) permission(s)")
        }
    }
    
    private func loadPermissions() {
        guard let data = userDefaults.data(forKey: permissionsKey),
              let decoded = try? JSONDecoder().decode([String: PermissionStatus].self, from: data) else {
            return
        }
        
        permissions = decoded
    }
    
    // MARK: - Private Helpers
    
    private func permissionKey(appletId: String, namespace: String) -> String {
        "\(appletId).\(namespace)"
    }
}

// MARK: - Permission Request Context

struct PermissionRequest {
    let appletId: String
    let appletName: String
    let namespace: String
    let reason: String
    
    init(applet: AppletManifest, namespace: String, reason: String) {
        self.appletId = applet.id
        self.appletName = applet.name
        self.namespace = namespace
        self.reason = reason
    }
}

// MARK: - Convenience Extensions

extension AppletPermissionManager {
    // Check multiple permissions at once
    func hasAllPermissions(appletId: String, namespaces: [String]) -> Bool {
        namespaces.allSatisfy { hasPermission(appletId: appletId, namespace: $0) }
    }
    
    // Request multiple permissions at once
    func requestPermissions(appletId: String, namespaces: [String]) async throws -> Bool {
        var allGranted = true
        
        for namespace in namespaces {
            let status = try await requestPermission(appletId: appletId, namespace: namespace)
            if status != .granted {
                allGranted = false
            }
        }
        
        return allGranted
    }
}
