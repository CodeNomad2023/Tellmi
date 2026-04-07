//
//  AppletPanel.swift
//  Tellmi
//
//  Top-level panel model - exists once in global registry.
//

import Foundation

struct AppletPanel: Identifiable, Codable {
    // Identity
    let id: UUID
    var createdAt: Date
    var updatedAt: Date
    
    // Configuration
    var config: AppletPanelConfig
    var manifest: AppletManifest
    
    // State (runtime, not in config)
    var state: PanelState
    
    // Display
    var displaySize: DisplaySize
    var layoutPreferences: LayoutPreferences?
    
    // Platform
    var dataNamespace: String
    var platformCapabilities: [PlatformCapability]
    var permissions: [Permission]
    
    init(id: UUID = UUID(), config: AppletPanelConfig) {
        self.id = id
        self.createdAt = Date()
        self.updatedAt = Date()
        self.config = config
        self.manifest = AppletManifest.default(for: config.type)
        
        // Initialize state with current value from dataBinding
        var initialState = PanelState()
        if let currentValue = config.dataBinding.currentValue {
            initialState.currentValue = currentValue
        }
        self.state = initialState
        
        self.displaySize = .full  // MVP default
        self.dataNamespace = config.dataBinding.namespace
        self.platformCapabilities = []
        self.permissions = []
    }
}

// MARK: - AppletManifest Extension

extension AppletManifest {
    static func `default`(for type: PanelType) -> AppletManifest {
        let id = "com.tellmi.panel.\(type.rawValue)"
        return AppletManifest(
            id: id,
            name: type.rawValue.capitalized,
            version: "1.0.0",
            author: "Tellmi",
            description: "Built-in \(type.rawValue) panel",
            provides: AppletManifest.ProvidesCapabilities(
                dataNamespaces: ["\(type.rawValue).data"],
                actions: [],
                triggers: []
            ),
            requires: AppletManifest.RequiresCapabilities(
                platformServices: ["dataStore"],
                permissions: [],
                dataNamespaces: ["\(type.rawValue).data"]
            ),
            displayPreference: nil
        )
    }
}
