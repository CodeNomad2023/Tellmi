//
//  RingGraphTest.swift
//  Tellmi
//
//  Test case: Ring + Bar Graph + Dotted Average Line
//  Proves config-driven composition works!
//

import SwiftUI

struct RingGraphTest: View {
    @StateObject private var panelRegistry = PanelRegistry.shared
    @State private var testPanelId: UUID?
    
    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                if let panelId = testPanelId {
                    UniversalPanelRenderer(panelId: panelId)
                        .frame(maxHeight: 500)
                    
                    Button("Switch to Numeric Layout") {
                        switchToNumeric(panelId)
                    }
                    .padding()
                    
                    Button("Switch Back to Ring + Graph") {
                        switchToRingGraph(panelId)
                    }
                    .padding()
                } else {
                    Button("Create Steps Tracker (Ring + Graph)") {
                        createRingGraphPanel()
                    }
                    .padding()
                }
            }
            .padding()
        }
    }
    
    private func createRingGraphPanel() {
        // Create elements array: Ring + Graph side-by-side
        let elements: [DisplayElement] = [
            // Title
            DisplayElement(
                type: .text,
                binding: "Daily Steps",
                style: ElementStyle(size: 20, weight: "bold", color: "#000000")
            ),
            
            DisplayElement(type: .spacer, binding: "", style: ElementStyle(size: 16)),
            
            // Ring showing today's progress
            DisplayElement(
                type: .ring,
                binding: "steps.daily",
                style: ElementStyle(size: 140, color: "#34C759")
            ),
            
            DisplayElement(type: .spacer, binding: "", style: ElementStyle(size: 24)),
            
            // Bar graph showing last 7 days
            DisplayElement(
                type: .barGraph,
                binding: "steps.weekly",
                style: ElementStyle(size: 150, color: "#34C759"),
                data: [
                    "bars": AnyCodable([
                        ["label": "Mon", "value": 8500],
                        ["label": "Tue", "value": 9200],
                        ["label": "Wed", "value": 7800],
                        ["label": "Thu", "value": 10500],
                        ["label": "Fri", "value": 9800],
                        ["label": "Sat", "value": 12000],
                        ["label": "Sun", "value": 7842]  // Today (current)
                    ]),
                    "showAverage": AnyCodable(true)
                ]
            ),
            
            DisplayElement(type: .spacer, binding: "", style: ElementStyle(size: 16)),
            
            // Summary text
            DisplayElement(
                type: .text,
                binding: "Weekly Average: 9,377 steps/day",
                style: ElementStyle(size: 14, color: "#666666", alignment: "center")
            )
        ]
        
        let displayConfig = DisplayConfig(
            layout: .list,
            elements: elements,
            showHeader: true,
            showFooter: false
        )
        
        var config = AppletPanelConfig(
            type: .counter,
            title: "Steps Tracker",
            displayConfig: displayConfig,
            dataBinding: DataBinding(
                source: .manual,
                namespace: "steps.daily",
                currentValue: AnyCodable(7842),
                goalValue: AnyCodable(10000),
                unit: "steps"
            )
        )
        
        config.icon = "figure.walk"
        config.color = "#34C759"
        config.interactionConfig.tapAction = .increment
        
        var panel = AppletPanel(config: config)
        panel.config.dataBinding.incrementAmount = 1000  // Add 1000 steps per tap
        
        panelRegistry.register(panel: panel)
        testPanelId = panel.id
        
        print("✅ Created Ring + Graph panel: \(panel.id)")
    }
    
    private func switchToNumeric(_ panelId: UUID) {
        guard var panel = panelRegistry.panels[panelId] else { return }
        
        // Change to numeric layout (simple counter)
        panel.config.displayConfig.layout = .numeric
        panel.updatedAt = Date()
        
        panelRegistry.update(panelId: panelId, config: panel.config)
        
        print("🔄 Switched to numeric layout")
    }
    
    private func switchToRingGraph(_ panelId: UUID) {
        guard var panel = panelRegistry.panels[panelId] else { return }
        
        // Recreate elements
        let elements: [DisplayElement] = [
            DisplayElement(
                type: .text,
                binding: "Daily Steps",
                style: ElementStyle(size: 20, weight: "bold", color: "#000000")
            ),
            DisplayElement(type: .spacer, binding: "", style: ElementStyle(size: 16)),
            DisplayElement(
                type: .ring,
                binding: "steps.daily",
                style: ElementStyle(size: 140, color: "#34C759")
            ),
            DisplayElement(type: .spacer, binding: "", style: ElementStyle(size: 24)),
            DisplayElement(
                type: .barGraph,
                binding: "steps.weekly",
                style: ElementStyle(size: 150, color: "#34C759"),
                data: [
                    "bars": AnyCodable([
                        ["label": "Mon", "value": 8500],
                        ["label": "Tue", "value": 9200],
                        ["label": "Wed", "value": 7800],
                        ["label": "Thu", "value": 10500],
                        ["label": "Fri", "value": 9800],
                        ["label": "Sat", "value": 12000],
                        ["label": "Sun", "value": Double((panel.state.currentValue?.value as? Double) ?? 7842)]
                    ]),
                    "showAverage": AnyCodable(true)
                ]
            ),
            DisplayElement(type: .spacer, binding: "", style: ElementStyle(size: 16)),
            DisplayElement(
                type: .text,
                binding: "Weekly Average: 9,377 steps/day",
                style: ElementStyle(size: 14, color: "#666666", alignment: "center")
            )
        ]
        
        panel.config.displayConfig.layout = .list
        panel.config.displayConfig.elements = elements
        panel.updatedAt = Date()
        
        panelRegistry.update(panelId: panelId, config: panel.config)
        
        print("🔄 Switched to ring + graph layout")
    }
}

#Preview {
    RingGraphTest()
}
