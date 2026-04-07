//
//  PanelRegistry.swift
//  Tellmi
//
//  Global panel pool - all panels exist once here.
//

import Foundation
import Combine

@MainActor
class PanelRegistry: ObservableObject {
    static let shared = PanelRegistry()
    
    @Published var panels: [UUID: AppletPanel] = [:]
    @Published var updateTrigger: Int = 0  // Force UI refresh
    
    private let persistence = PersistenceService.shared
    
    private init() {
        loadPanels()
    }
    
    // MARK: - Panel Management
    
    func register(panel: AppletPanel) {
        panels[panel.id] = panel
        save()
        
        // Write to platform dataStore for intelligence
        Task {
            await writeToPlatform(panel)
        }
        
        print("📦 PanelRegistry: Registered panel \(panel.config.title) (id: \(panel.id))")
    }
    
    func update(panelId: UUID, config: AppletPanelConfig) {
        guard var panel = panels[panelId] else {
            print("❌ PanelRegistry: Panel \(panelId) not found for update")
            return
        }
        
        panel.config = config
        panel.updatedAt = Date()
        
        // Force SwiftUI to detect change
        objectWillChange.send()
        panels[panelId] = panel
        updateTrigger += 1  // Force view refresh
        
        save()
        
        // Update platform dataStore
        Task {
            await writeToPlatform(panel)
        }
        
        print("📦 PanelRegistry: Updated panel \(panel.config.title)")
    }
    
    func updateState(panelId: UUID, state: PanelState) {
        guard var panel = panels[panelId] else {
            print("❌ PanelRegistry: Panel \(panelId) not found for state update")
            return
        }
        
        panel.state = state
        panels[panelId] = panel
        save()
        
        // Write state to platform dataStore
        Task {
            await writeToPlatform(panel)
        }
    }
    
    func delete(panelId: UUID) {
        guard let panel = panels[panelId] else { return }
        
        panels.removeValue(forKey: panelId)
        save()
        
        print("📦 PanelRegistry: Deleted panel \(panel.config.title)")
    }
    
    // MARK: - Platform Integration
    
    private func writeToPlatform(_ panel: AppletPanel) async {
        // Write panel data to platform for intelligence/cross-applet access
        let namespace = panel.dataNamespace
        
        // Create a proper Codable struct
        struct PanelData: Codable {
            let value: Double?
            let goal: Double?
            let unit: String?
            let type: String
            let timestamp: Double
        }
        
        let valueDouble = (panel.state.currentValue?.value as? Double) 
            ?? (panel.state.currentValue?.value as? Int).map(Double.init)
        let goalDouble = (panel.config.dataBinding.goalValue?.value as? Double)
            ?? (panel.config.dataBinding.goalValue?.value as? Int).map(Double.init)
        
        let panelData = PanelData(
            value: valueDouble,
            goal: goalDouble,
            unit: panel.config.dataBinding.unit,
            type: panel.config.type.rawValue,
            timestamp: Date().timeIntervalSince1970
        )
        
        do {
            let encoder = JSONEncoder()
            let jsonData = try encoder.encode(panelData)
            try await TellmiPlatform.shared.dataStore.write(
                namespace: namespace,
                data: jsonData,
                appletId: panel.manifest.id
            )
        } catch {
            print("❌ Failed to write panel data to platform: \(error)")
        }
    }
    
    // MARK: - Persistence
    
    private func save() {
        persistence.savePanels(panels)
    }
    
    private func loadPanels() {
        panels = persistence.loadPanels()
        print("📦 PanelRegistry: Loaded \(panels.count) panels from persistence")
    }
}
