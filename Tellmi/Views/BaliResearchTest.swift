//
//  BaliResearchTest.swift
//  Tellmi
//
//  Test case for rich content research panels (Bali travel example)
//

import SwiftUI

struct BaliResearchTest: View {
    @StateObject private var panelRegistry = PanelRegistry.shared
    @State private var testPanelId: UUID?
    
    var body: some View {
        VStack {
            if let panelId = testPanelId {
                UniversalPanelRenderer(panelId: panelId)
                    .frame(maxHeight: 600)
                
                Button("Update with Restaurants") {
                    addRestaurants(to: panelId)
                }
                .padding()
            } else {
                Button("Create Bali Research Panel") {
                    createBaliPanel()
                }
                .padding()
            }
        }
        .padding()
    }
    
    private func createBaliPanel() {
        // Create rich content panel with formatted text
        let elements: [DisplayElement] = [
            DisplayElement(
                type: .text,
                binding: "🏝️ **Ubud** - Cultural heart of Bali\n\n**Hotel:** Maya Ubud Resort & Spa\n**Why:** Stunning valley views, infinity pools, traditional Balinese architecture\n**Price:** $200-300/night",
                style: ElementStyle(size: 14, color: "#000000")
            ),
            DisplayElement(type: .separator, binding: "", style: nil),
            DisplayElement(
                type: .text,
                binding: "🌊 **Seminyak** - Beach & nightlife\n\n**Hotel:** The Legian Seminyak\n**Why:** Beachfront luxury, world-class dining, sunset views\n**Price:** $250-350/night",
                style: ElementStyle(size: 14, color: "#000000")
            ),
            DisplayElement(type: .separator, binding: "", style: nil),
            DisplayElement(
                type: .text,
                binding: "🌴 **Uluwatu** - Cliffside paradise\n\n**Hotel:** Six Senses Uluwatu\n**Why:** Dramatic cliff views, surf breaks, sunset temple\n**Price:** $400-600/night",
                style: ElementStyle(size: 14, color: "#000000")
            ),
            DisplayElement(type: .separator, binding: "", style: nil),
            DisplayElement(
                type: .text,
                binding: "⛰️ **Munduk** - Mountain retreat\n\n**Hotel:** Munduk Moding Plantation\n**Why:** Coffee plantations, waterfalls, cool climate\n**Price:** $150-250/night",
                style: ElementStyle(size: 14, color: "#000000")
            )
        ]
        
        let displayConfig = DisplayConfig(
            layout: .text,
            elements: elements,
            showHeader: true,
            showFooter: false
        )
        
        var config = AppletPanelConfig(
            type: .text,
            title: "Bali Travel Research",
            displayConfig: displayConfig,
            dataBinding: DataBinding(source: .manual, namespace: "travel.bali")
        )
        
        config.subtitle = "Four amazing destinations with hotel recommendations"
        config.icon = "airplane"
        config.color = "#FF6B35"
        
        let panel = AppletPanel(config: config)
        panelRegistry.register(panel: panel)
        testPanelId = panel.id
        
        print("✅ Created Bali research panel: \(panel.id)")
    }
    
    private func addRestaurants(to panelId: UUID) {
        guard var panel = panelRegistry.panels[panelId] else { return }
        
        // Add restaurant info to each location
        let updatedElements: [DisplayElement] = [
            DisplayElement(
                type: .text,
                binding: "🏝️ **Ubud** - Cultural heart of Bali\n\n**Hotel:** Maya Ubud Resort & Spa\n**Why:** Stunning valley views, infinity pools, traditional Balinese architecture\n**Price:** $200-300/night\n\n**Restaurant:** Locavore - Modern Indonesian fine dining (Michelin-level)",
                style: ElementStyle(size: 14, color: "#000000")
            ),
            DisplayElement(type: .separator, binding: "", style: nil),
            DisplayElement(
                type: .text,
                binding: "🌊 **Seminyak** - Beach & nightlife\n\n**Hotel:** The Legian Seminyak\n**Why:** Beachfront luxury, world-class dining, sunset views\n**Price:** $250-350/night\n\n**Restaurant:** Merah Putih - Contemporary Indonesian in stunning venue",
                style: ElementStyle(size: 14, color: "#000000")
            ),
            DisplayElement(type: .separator, binding: "", style: nil),
            DisplayElement(
                type: .text,
                binding: "🌴 **Uluwatu** - Cliffside paradise\n\n**Hotel:** Six Senses Uluwatu\n**Why:** Dramatic cliff views, surf breaks, sunset temple\n**Price:** $400-600/night\n\n**Restaurant:** Single Fin - Beachfront dining with surf views",
                style: ElementStyle(size: 14, color: "#000000")
            ),
            DisplayElement(type: .separator, binding: "", style: nil),
            DisplayElement(
                type: .text,
                binding: "⛰️ **Munduk** - Mountain retreat\n\n**Hotel:** Munduk Moding Plantation\n**Why:** Coffee plantations, waterfalls, cool climate\n**Price:** $150-250/night\n\n**Restaurant:** Warung Salah Ijah - Authentic Balinese home cooking",
                style: ElementStyle(size: 14, color: "#000000")
            )
        ]
        
        panel.config.displayConfig.elements = updatedElements
        panel.config.subtitle = "Four destinations with hotels AND restaurants"
        panel.updatedAt = Date()
        
        panelRegistry.update(panelId: panelId, config: panel.config)
        
        print("✅ Updated Bali panel with restaurants")
    }
}

#Preview {
    BaliResearchTest()
}
