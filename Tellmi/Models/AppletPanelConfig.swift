//
//  AppletPanelConfig.swift
//  Tellmi
//
//  Unified configuration schema for all panel types.
//

import Foundation
import SwiftUI

struct AppletPanelConfig: Identifiable, Codable {
    // Identity
    let id: UUID
    var type: PanelType
    
    // Metadata
    var title: String
    var subtitle: String?
    var description: String?
    var icon: String?  // SF Symbol name
    var color: String?  // Hex color
    
    // Account Binding (for Microsoft/third-party panels)
    var accountId: String?
    var accountName: String?  // Human-readable account name (e.g., "Appax", "Nuventrus")
    
    // Renderer Selection
    var rendererType: String?  // e.g., "email", "calendar.apple", "calendar.microsoft"
    
    // Display
    var displayConfig: DisplayConfig
    var styleConfig: StyleConfig
    
    // Interaction
    var interactionConfig: InteractionConfig
    
    // Data
    var dataBinding: DataBinding
    var refreshConfig: RefreshConfig?
    
    // Intelligence
    var intelligenceConfig: IntelligenceConfig?
    
    // Custom
    var customFields: [String: AnyCodable]?
    
    init(
        id: UUID = UUID(),
        type: PanelType,
        title: String,
        displayConfig: DisplayConfig,
        dataBinding: DataBinding
    ) {
        self.id = id
        self.type = type
        self.title = title
        self.displayConfig = displayConfig
        self.dataBinding = dataBinding
        self.interactionConfig = InteractionConfig()
        self.styleConfig = StyleConfig()
    }
}

// MARK: - Display Config

struct DisplayConfig: Codable {
    var layout: LayoutType
    var elements: [DisplayElement]
    var showHeader: Bool
    var showFooter: Bool
    var backgroundColor: String?
    var borderRadius: CGFloat?
    
    init(
        layout: LayoutType = .auto,
        elements: [DisplayElement] = [],
        showHeader: Bool = true,
        showFooter: Bool = false
    ) {
        self.layout = layout
        self.elements = elements
        self.showHeader = showHeader
        self.showFooter = showFooter
    }
}

struct DisplayElement: Codable {
    var type: ElementType
    var binding: String
    var style: ElementStyle?
    var data: [String: AnyCodable]?  // Flexible data for complex elements
    
    enum ElementType: String, Codable {
        case text
        case number
        case icon
        case image
        case button
        case progress
        case ring           // Circular progress
        case barGraph       // Vertical bar chart
        case lineGraph      // Line chart
        case line           // Simple line (solid/dotted)
        case checkbox       // Checkbox item
        case spacer         // Flexible space
        case separator      // Divider
    }
}

struct ElementStyle: Codable {
    var size: CGFloat?
    var weight: String?         // "regular", "medium", "bold"
    var color: String?          // Hex color
    var lineLimit: Int?
    var alignment: String?      // "leading", "center", "trailing"
    var lineStyle: String?      // "solid", "dotted", "dashed"
    var cornerRadius: CGFloat?
    var padding: CGFloat?
}

// MARK: - Style Config

struct StyleConfig: Codable {
    // Colors
    var primaryColor: String?
    var secondaryColor: String?
    var accentColor: String?
    var backgroundColor: String?
    
    // Typography
    var titleFont: FontStyle?
    var bodyFont: FontStyle?
    
    // Spacing
    var padding: CGFloat?
    var cornerRadius: CGFloat?
    
    // Effects
    var shadow: ShadowStyle?
    var gradient: GradientStyle?
    var blur: BlurStyle?
    
    init() {
        // Defaults to system styling
    }
}

struct FontStyle: Codable {
    var size: CGFloat?
    var weight: String?  // "regular", "medium", "bold"
    var design: String?  // "default", "rounded", "monospaced"
}

struct ShadowStyle: Codable {
    var color: String
    var radius: CGFloat
    var x: CGFloat
    var y: CGFloat
}

struct GradientStyle: Codable {
    var colors: [String]
    var type: String  // "linear", "radial", "angular"
    var startPoint: String?  // "top", "bottom", "leading", "trailing"
    var endPoint: String?
}

struct BlurStyle: Codable {
    var radius: CGFloat
    var style: String  // "regular", "prominent", "ultraThin"
}

// MARK: - Interaction Config

struct InteractionConfig: Codable {
    var isInteractive: Bool
    var isEditable: Bool
    var tapAction: TapAction?
    var longPressAction: LongPressAction?
    var swipeActions: [SwipeAction]?
    var dragEnabled: Bool
    
    init(
        isInteractive: Bool = true,
        isEditable: Bool = true,
        dragEnabled: Bool = true
    ) {
        self.isInteractive = isInteractive
        self.isEditable = isEditable
        self.dragEnabled = dragEnabled
    }
}

struct SwipeAction: Codable {
    var direction: String  // "leading", "trailing"
    var title: String
    var icon: String?
    var color: String?
    var action: String  // Action identifier
}

// MARK: - Data Binding

struct DataBinding: Codable {
    var source: DataSource
    var namespace: String
    var filters: [DataFilter]?
    var limit: Int?
    var sort: SortConfig?
    
    // Value fields
    var currentValue: AnyCodable?
    var goalValue: AnyCodable?
    var unit: String?
    var incrementAmount: Double?  // For counters: how much to add per tap
    var metadata: [String: AnyCodable]?
    
    init(
        source: DataSource,
        namespace: String,
        currentValue: AnyCodable? = nil,
        goalValue: AnyCodable? = nil,
        unit: String? = nil
    ) {
        self.source = source
        self.namespace = namespace
        self.currentValue = currentValue
        self.goalValue = goalValue
        self.unit = unit
    }
}

struct DataFilter: Codable {
    var field: String
    var `operator`: String  // "equals", "contains", "greaterThan"
    var value: AnyCodable
}

struct SortConfig: Codable {
    var field: String
    var ascending: Bool
}

// MARK: - Refresh Config

struct RefreshConfig: Codable {
    var enabled: Bool
    var interval: TimeInterval
    var onlyWhenVisible: Bool
    var backgroundRefresh: Bool
    
    init(
        enabled: Bool = false,
        interval: TimeInterval = 300,  // 5 minutes default
        onlyWhenVisible: Bool = true,
        backgroundRefresh: Bool = false
    ) {
        self.enabled = enabled
        self.interval = interval
        self.onlyWhenVisible = onlyWhenVisible
        self.backgroundRefresh = backgroundRefresh
    }
}

// MARK: - Intelligence Config

struct IntelligenceConfig: Codable {
    var enabled: Bool
    var subsystems: [IntelligenceSubsystem]
    var insightPreferences: InsightPreferences?
    
    init(enabled: Bool = true) {
        self.enabled = enabled
        self.subsystems = IntelligenceSubsystem.allCases
    }
}

struct InsightPreferences: Codable {
    var autoAccept: Bool
    var notifyProactively: Bool
    var minConfidence: Double
}
