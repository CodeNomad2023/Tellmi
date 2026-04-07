//
//  PersistenceService.swift
//  Tellmi
//
//  Handles saving/loading panels and tabs (UserDefaults + iCloud).
//

import Foundation

@MainActor
class PersistenceService {
    static let shared = PersistenceService()
    
    private let panelsKey = "com.tellmi.panels.v2"
    private let tabsKey = "com.tellmi.tabs.v2"
    private let activeTabKey = "com.tellmi.activeTab.v2"
    
    private let userDefaults = UserDefaults.standard
    private let iCloudStore = NSUbiquitousKeyValueStore.default
    
    private init() {}
    
    // MARK: - Panels
    
    func savePanels(_ panels: [UUID: AppletPanel]) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        
        do {
            let data = try encoder.encode(panels)
            userDefaults.set(data, forKey: panelsKey)
            iCloudStore.set(data, forKey: panelsKey)
            iCloudStore.synchronize()
            
            print("💾 Saved \(panels.count) panels to persistence")
        } catch {
            print("❌ Failed to save panels: \(error)")
        }
    }
    
    func loadPanels() -> [UUID: AppletPanel] {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        
        // Try iCloud first (most recent)
        if let data = iCloudStore.data(forKey: panelsKey),
           let panels = try? decoder.decode([UUID: AppletPanel].self, from: data) {
            print("💾 Loaded \(panels.count) panels from iCloud")
            return panels
        }
        
        // Fallback to UserDefaults
        if let data = userDefaults.data(forKey: panelsKey),
           let panels = try? decoder.decode([UUID: AppletPanel].self, from: data) {
            print("💾 Loaded \(panels.count) panels from UserDefaults")
            return panels
        }
        
        print("💾 No persisted panels found")
        return [:]
    }
    
    // MARK: - Tabs
    
    func saveTabs(_ tabs: [UserTab]) {
        let encoder = JSONEncoder()
        
        do {
            let data = try encoder.encode(tabs)
            userDefaults.set(data, forKey: tabsKey)
            iCloudStore.set(data, forKey: tabsKey)
            iCloudStore.synchronize()
            
            print("💾 Saved \(tabs.count) tabs to persistence")
        } catch {
            print("❌ Failed to save tabs: \(error)")
        }
    }
    
    func loadTabs() -> [UserTab] {
        let decoder = JSONDecoder()
        
        // Try iCloud first
        if let data = iCloudStore.data(forKey: tabsKey),
           let tabs = try? decoder.decode([UserTab].self, from: data) {
            print("💾 Loaded \(tabs.count) tabs from iCloud")
            return tabs
        }
        
        // Fallback to UserDefaults
        if let data = userDefaults.data(forKey: tabsKey),
           let tabs = try? decoder.decode([UserTab].self, from: data) {
            print("💾 Loaded \(tabs.count) tabs from UserDefaults")
            return tabs
        }
        
        print("💾 No persisted tabs found")
        return []
    }
    
    // MARK: - Active Tab
    
    func saveActiveTabId(_ tabId: UUID) {
        let idString = tabId.uuidString
        userDefaults.set(idString, forKey: activeTabKey)
        iCloudStore.set(idString, forKey: activeTabKey)
        iCloudStore.synchronize()
    }
    
    func loadActiveTabId() -> UUID? {
        // Try iCloud first
        if let idString = iCloudStore.string(forKey: activeTabKey),
           let uuid = UUID(uuidString: idString) {
            return uuid
        }
        
        // Fallback to UserDefaults
        if let idString = userDefaults.string(forKey: activeTabKey),
           let uuid = UUID(uuidString: idString) {
            return uuid
        }
        
        return nil
    }
}
