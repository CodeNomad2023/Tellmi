//
//  UserTab.swift
//  Tellmi
//
//  User-created tabs that reference panels (not copies).
//

import Foundation

struct UserTab: Identifiable, Codable {
    let id: UUID
    var name: String              // "Home", "Work", "Health"
    var icon: String              // SF Symbol name
    var panelReferences: [UUID]   // Panel IDs to display
    var order: Int                // Tab bar position
    
    init(
        id: UUID = UUID(),
        name: String,
        icon: String,
        panelReferences: [UUID] = [],
        order: Int = 0
    ) {
        self.id = id
        self.name = name
        self.icon = icon
        self.panelReferences = panelReferences
        self.order = order
    }
}
