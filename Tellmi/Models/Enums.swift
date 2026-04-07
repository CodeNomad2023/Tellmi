//
//  Enums.swift
//  Tellmi
//
//  All panel-related enums.
//

import Foundation
import SwiftUI

// MARK: - Panel Type

enum PanelType: String, Codable, CaseIterable {
    case counter
    case progress
    case checklist
    case calendar
    case tasks
    case email
    case onedrive
    case health
    case text
    case quote
    case chart
    case list
    case grid
    case custom
    
    var defaultIcon: String {
        switch self {
        case .counter: return "number.circle"
        case .progress: return "chart.bar.fill"
        case .checklist: return "checklist"
        case .calendar: return "calendar"
        case .tasks: return "checkmark.circle"
        case .email: return "envelope"
        case .onedrive: return "folder.fill"
        case .health: return "figure.walk"
        case .text: return "text.alignleft"
        case .quote: return "quote.bubble"
        case .chart: return "chart.line.uptrend.xyaxis"
        case .list: return "list.bullet"
        case .grid: return "square.grid.2x2"
        case .custom: return "app.fill"
        }
    }
}

// MARK: - Display Size

enum DisplaySize: String, Codable {
    case compact   // Post-MVP: 1 column (33% width)
    case medium    // Post-MVP: 2 columns (66% width)
    case full      // MVP: Full width (100%)
    case flexible  // Post-MVP: User-resizable
    
    var columnSpan: Int {
        switch self {
        case .compact: return 1
        case .medium: return 2
        case .full: return 3
        case .flexible: return 1
        }
    }
}

// MARK: - Layout Type

enum LayoutType: String, Codable {
    case auto       // System chooses based on type
    case numeric    // Large number + unit
    case progress   // Progress bar/ring
    case list       // Vertical list
    case grid       // Grid layout
    case calendar   // Calendar view
    case chart      // Chart/graph
    case text       // Text content
    case custom     // Custom SwiftUI
}

// MARK: - Interaction

enum TapAction: String, Codable {
    case increment      // Counter: add 1
    case toggle         // Checklist: flip state
    case expand         // Show detail view
    case openDetail     // Full-screen modal
    case execute        // Run custom action
    case none
}

enum LongPressAction: String, Codable {
    case showMenu       // Context menu
    case enterMoveMode  // Drag-to-reorder
    case showDetails    // Full info
    case edit           // Edit mode
}

// MARK: - Data Source

enum DataSource: Codable, Equatable {
    case manual          // User input
    case calendar        // Apple Calendar
    case tasks           // Apple Reminders
    case email           // Email bridge
    case health          // HealthKit
    case platform        // CrossAppletDataStore
    case scheduled       // Scheduler
    case intelligence    // Intelligence Engine
    case integration(name: String, method: String)     // Third-party (with params)
    case staticValue(String)   // Static text/data
    case computed(String)      // Computed expression
    
    // Codable conformance for enum with associated values
    enum CodingKeys: String, CodingKey {
        case type
        case name
        case method
        case value
        case expression
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let type = try container.decode(String.self, forKey: .type)
        
        switch type {
        case "manual": self = .manual
        case "calendar": self = .calendar
        case "tasks": self = .tasks
        case "email": self = .email
        case "health": self = .health
        case "platform": self = .platform
        case "scheduled": self = .scheduled
        case "intelligence": self = .intelligence
        case "integration":
            let name = try container.decode(String.self, forKey: .name)
            let method = try container.decode(String.self, forKey: .method)
            self = .integration(name: name, method: method)
        case "staticValue":
            let value = try container.decode(String.self, forKey: .value)
            self = .staticValue(value)
        case "computed":
            let expression = try container.decode(String.self, forKey: .expression)
            self = .computed(expression)
        default:
            self = .manual
        }
    }
    
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        
        switch self {
        case .manual:
            try container.encode("manual", forKey: .type)
        case .calendar:
            try container.encode("calendar", forKey: .type)
        case .tasks:
            try container.encode("tasks", forKey: .type)
        case .email:
            try container.encode("email", forKey: .type)
        case .health:
            try container.encode("health", forKey: .type)
        case .platform:
            try container.encode("platform", forKey: .type)
        case .scheduled:
            try container.encode("scheduled", forKey: .type)
        case .intelligence:
            try container.encode("intelligence", forKey: .type)
        case .integration(let name, let method):
            try container.encode("integration", forKey: .type)
            try container.encode(name, forKey: .name)
            try container.encode(method, forKey: .method)
        case .staticValue(let value):
            try container.encode("staticValue", forKey: .type)
            try container.encode(value, forKey: .value)
        case .computed(let expression):
            try container.encode("computed", forKey: .type)
            try container.encode(expression, forKey: .expression)
        }
    }
}

// MARK: - Platform Capability

enum PlatformCapability: String, Codable {
    case dataSharing      // CrossAppletDataStore
    case intelligence     // Intelligence Engine
    case scheduler        // ScheduledContentManager
    case authentication   // OAuth, API keys
    case notifications    // Local notifications
    case bridge           // Platform bridges (Email/Calendar/Tasks)
}

// MARK: - Permission

enum Permission: String, Codable {
    case calendar
    case reminders
    case contacts
    case health
    case notifications
    case location
    case camera
    case photos
}

// MARK: - Intelligence Subsystem

enum IntelligenceSubsystem: String, Codable, CaseIterable {
    case conflicts
    case trends
    case correlations
    case predictions
    case orchestration
}
