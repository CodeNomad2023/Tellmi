//
//  TabContentView.swift
//  Tellmi
//
//  Displays panels for a given tab (references, not copies).
//

import SwiftUI

struct TabContentView: View {
    let tab: UserTab
    @ObservedObject var panelRegistry = PanelRegistry.shared
    
    var body: some View {
        ScrollView {
            LazyVStack(spacing: 16) {
                ForEach(panelsForTab) { panel in
                    PanelCardView(panel: panel)
                }
            }
            .padding()
            .padding(.bottom, 80) // Space for tab bar
        }
    }
    
    private var panelsForTab: [AppletPanel] {
        tab.panelReferences.compactMap { panelRegistry.panels[$0] }
    }
}

#Preview {
    let tab = UserTab(name: "Home", icon: "house", panelReferences: [])
    return TabContentView(tab: tab)
}
