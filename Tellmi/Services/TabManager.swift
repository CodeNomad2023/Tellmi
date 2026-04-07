//
//  TabManager.swift
//  Tellmi
//
//  Manages user-created tabs (collections of panel references).
//

import Foundation
import Combine

@MainActor
class TabManager: ObservableObject {
    static let shared = TabManager()
    
    @Published var tabs: [UserTab] = []
    @Published var activeTabId: UUID?
    
    private let persistence = PersistenceService.shared
    
    private init() {
        loadTabs()
        
        // Set active tab to first if none set
        if activeTabId == nil {
            activeTabId = tabs.first?.id
        }
    }
    
    // MARK: - Tab Management
    
    func createTab(name: String, icon: String) -> UserTab {
        let tab = UserTab(
            id: UUID(),
            name: name,
            icon: icon,
            panelReferences: [],
            order: tabs.count
        )
        
        tabs.append(tab)
        save()
        
        print("📑 TabManager: Created tab '\(name)' (id: \(tab.id))")
        
        return tab
    }
    
    func addPanel(panelId: UUID, to tabId: UUID) {
        guard let index = tabs.firstIndex(where: { $0.id == tabId }) else {
            print("❌ TabManager: Tab \(tabId) not found")
            return
        }
        
        if !tabs[index].panelReferences.contains(panelId) {
            tabs[index].panelReferences.append(panelId)
            save()
            
            print("📑 TabManager: Added panel \(panelId) to tab '\(tabs[index].name)'")
        }
    }
    
    func removePanel(panelId: UUID, from tabId: UUID) {
        guard let index = tabs.firstIndex(where: { $0.id == tabId }) else {
            print("❌ TabManager: Tab \(tabId) not found")
            return
        }
        
        tabs[index].panelReferences.removeAll { $0 == panelId }
        save()
        
        print("📑 TabManager: Removed panel \(panelId) from tab '\(tabs[index].name)'")
    }
    
    func reorderPanels(in tabId: UUID, from: Int, to: Int) {
        guard let index = tabs.firstIndex(where: { $0.id == tabId }) else {
            print("❌ TabManager: Tab \(tabId) not found")
            return
        }
        
        let panel = tabs[index].panelReferences.remove(at: from)
        tabs[index].panelReferences.insert(panel, at: to)
        save()
        
        print("📑 TabManager: Reordered panels in tab '\(tabs[index].name)'")
    }
    
    func renameTab(tabId: UUID, newName: String) {
        guard let index = tabs.firstIndex(where: { $0.id == tabId }) else {
            print("❌ TabManager: Tab \(tabId) not found")
            return
        }
        
        let oldName = tabs[index].name
        tabs[index].name = newName
        save()
        
        print("📑 TabManager: Renamed tab from '\(oldName)' to '\(newName)'")
    }
    
    func deleteTab(tabId: UUID) {
        guard let tab = tabs.first(where: { $0.id == tabId }) else { return }
        
        tabs.removeAll { $0.id == tabId }
        
        // If deleted active tab, switch to first
        if activeTabId == tabId {
            activeTabId = tabs.first?.id
        }
        
        save()
        
        print("📑 TabManager: Deleted tab '\(tab.name)'")
    }
    
    // MARK: - Persistence
    
    private func save() {
        persistence.saveTabs(tabs)
    }
    
    private func loadTabs() {
        tabs = persistence.loadTabs()
        
        if let savedActiveId = persistence.loadActiveTabId(), tabs.contains(where: { $0.id == savedActiveId }) {
            activeTabId = savedActiveId
        }
        
        print("📑 TabManager: Loaded \(tabs.count) tabs from persistence")
    }
    
    func saveActiveTab() {
        if let activeId = activeTabId {
            persistence.saveActiveTabId(activeId)
        }
    }
}
