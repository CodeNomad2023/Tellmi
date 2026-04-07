//
//  TellmiPlatform.swift
//  Tellmi
//
//  Central platform layer - exposes capabilities to applet panels.
//  Updated March 29, 2026: Unified applet panel architecture
//

import Foundation
import Combine

@MainActor
final class TellmiPlatform: ObservableObject {
    static let shared = TellmiPlatform()
    
    // Platform Services
    let dataStore: CrossAppletDataStore
    let permissionManager: AppletPermissionManager
    let scheduler: ScheduledContentManager
    // Future services (Milestone 3B+):
    // let naturalLanguageParser: NaturalLanguageService
    // let predictionEngine: PredictionService
    // let frustrationDetector: FrustrationService
    
    // Registered Applets
    @Published private(set) var registeredApplets: [String: AppletManifest] = [:]
    
    private init() {
        self.dataStore = CrossAppletDataStore()
        self.permissionManager = AppletPermissionManager()
        self.scheduler = ScheduledContentManager.shared
        
        print("🌐 TellmiPlatform initialized")
        print("🌐 Architecture: Unified Applet Panel System")
    }
    
    // MARK: - Applet Lifecycle
    
    func registerApplet(_ manifest: AppletManifest) async throws {
        print("🌐 Registering applet panel: \(manifest.name) (id: \(manifest.id))")
        
        // Validate manifest
        try validateManifest(manifest)
        
        // Check if already registered
        guard registeredApplets[manifest.id] == nil else {
            throw PlatformError.appletAlreadyRegistered(manifest.id)
        }
        
        // Register
        registeredApplets[manifest.id] = manifest
        
        print("🌐 Applet panel registered: \(manifest.name)")
        print("🌐   Provides: \(manifest.provides.dataNamespaces.joined(separator: ", "))")
        print("🌐   Requires: \(manifest.requires.platformServices.joined(separator: ", "))")
    }
    
    func unregisterApplet(_ appletId: String) async {
        print("🌐 Unregistering applet panel: \(appletId)")
        registeredApplets.removeValue(forKey: appletId)
    }
    
    func getApplet(_ appletId: String) -> AppletManifest? {
        registeredApplets[appletId]
    }
    
    func getAllApplets() -> [AppletManifest] {
        Array(registeredApplets.values)
    }
    
    // MARK: - Validation
    
    private func validateManifest(_ manifest: AppletManifest) throws {
        // Check required fields
        guard !manifest.id.isEmpty else {
            throw PlatformError.invalidManifest("id is required")
        }
        
        guard !manifest.name.isEmpty else {
            throw PlatformError.invalidManifest("name is required")
        }
        
        // Validate version format (semver)
        guard isValidVersion(manifest.version) else {
            throw PlatformError.invalidManifest("version must be semver format (e.g., 1.0.0)")
        }
        
        // Validate required services exist
        for service in manifest.requires.platformServices {
            guard isValidService(service) else {
                throw PlatformError.invalidManifest("Unknown service: \(service)")
            }
        }
    }
    
    private func isValidService(_ service: String) -> Bool {
        let validServices = ["scheduler", "dataStore", "nlp", "prediction", "auth", "frustration"]
        return validServices.contains(service)
    }
    
    private func isValidVersion(_ version: String) -> Bool {
        // Simple semver check: X.Y.Z
        let components = version.split(separator: ".")
        return components.count == 3 && components.allSatisfy { Int($0) != nil }
    }
}

// MARK: - Errors

enum PlatformError: LocalizedError {
    case appletAlreadyRegistered(String)
    case appletNotFound(String)
    case invalidManifest(String)
    case permissionDenied(String, String)
    case namespaceNotFound(String)
    
    var errorDescription: String? {
        switch self {
        case .appletAlreadyRegistered(let id):
            return "Applet panel already registered: \(id)"
        case .appletNotFound(let id):
            return "Applet panel not found: \(id)"
        case .invalidManifest(let reason):
            return "Invalid applet manifest: \(reason)"
        case .permissionDenied(let appletId, let namespace):
            return "Permission denied: \(appletId) cannot access \(namespace)"
        case .namespaceNotFound(let namespace):
            return "Data namespace not found: \(namespace)"
        }
    }
}
