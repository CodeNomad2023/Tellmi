//
//  PanelCardView.swift
//  Tellmi
//
//  Wrapper for all panels - handles tap/long-press interactions.
//

import SwiftUI

struct PanelCardView: View {
    let panel: AppletPanel
    @ObservedObject var tabManager = TabManager.shared
    @ObservedObject var panelRegistry = PanelRegistry.shared
    @State private var showingDetail = false
    @State private var showingMoveMenu = false
    
    var body: some View {
        VStack(spacing: 0) {
            // Panel content (type-specific rendering)
            PanelRenderer(panel: panel)
        }
        .frame(maxWidth: .infinity)
        .background(backgroundColor)
        .cornerRadius(16)
        .shadow(color: .black.opacity(0.1), radius: 8, x: 0, y: 2)
        .onTapGesture {
            if panel.config.interactionConfig.tapAction == .openDetail {
                showingDetail = true
            }
        }
        .onLongPressGesture {
            showingMoveMenu = true
        }
        .sheet(isPresented: $showingDetail) {
            PanelDetailView(panel: panel)
        }
        .confirmationDialog("Panel Options", isPresented: $showingMoveMenu) {
            Button("Remove from This Tab") {
                removeFromCurrentTab()
            }
            
            Button("Delete Panel Everywhere", role: .destructive) {
                deletePanel()
            }
            
            Button("Cancel", role: .cancel) {}
        }
    }
    
    private var backgroundColor: Color {
        if let hex = panel.config.styleConfig.backgroundColor {
            return Color(hex: hex)
        }
        return Color(.secondarySystemBackground)
    }
    
    private func removeFromCurrentTab() {
        guard let activeTabId = tabManager.activeTabId else { return }
        tabManager.removePanel(panelId: panel.id, from: activeTabId)
    }
    
    private func deletePanel() {
        // Remove from all tabs
        for tab in tabManager.tabs {
            if tab.panelReferences.contains(panel.id) {
                tabManager.removePanel(panelId: panel.id, from: tab.id)
            }
        }
        
        // Delete from registry
        panelRegistry.delete(panelId: panel.id)
    }
}

// MARK: - Color Extension

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 0, 0, 0)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}

#Preview {
    let config = AppletPanelConfig(
        type: .counter,
        title: "Water",
        displayConfig: DisplayConfig(layout: .numeric),
        dataBinding: DataBinding(source: .manual, namespace: "water.daily")
    )
    let panel = AppletPanel(config: config)
    return PanelCardView(panel: panel)
        .padding()
}
