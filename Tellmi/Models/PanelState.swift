//
//  PanelState.swift
//  Tellmi
//
//  Runtime state for panels (not persisted in config).
//

import Foundation

struct PanelState: Codable {
    var currentValue: AnyCodable?
    var lastUpdate: Date?
    var metadata: [String: AnyCodable]
    var isExpanded: Bool
    var isLoading: Bool
    var error: String?
    
    init() {
        self.metadata = [:]
        self.isExpanded = false
        self.isLoading = false
    }
}

// MARK: - Layout Preferences (Future: Grid Layout)

struct LayoutPreferences: Codable {
    var position: GridPosition?
    var size: GridSize?
    var pinned: Bool
    
    init(pinned: Bool = false) {
        self.pinned = pinned
    }
}

struct GridPosition: Codable {
    var row: Int
    var column: Int
}

struct GridSize: Codable {
    var columns: Int  // 1-3
    var rows: Int     // 1-N
}
