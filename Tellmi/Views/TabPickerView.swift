//
//  TabPickerView.swift
//  Tellmi
//
//  Pick which tab(s) to add panel to.
//

import SwiftUI

struct TabPickerView: View {
    let panel: AppletPanel
    @Binding var isPresented: Bool
    
    @ObservedObject var tabManager = TabManager.shared
    @State private var selectedTabs: Set<UUID> = []
    
    var body: some View {
        NavigationView {
            List {
                Section {
                    ForEach(tabManager.tabs) { tab in
                        Button(action: {
                            toggleTab(tab)
                        }) {
                            HStack {
                                Image(systemName: tab.icon)
                                    .foregroundColor(.blue)
                                
                                Text(tab.name)
                                    .foregroundColor(.primary)
                                
                                Spacer()
                                
                                if tab.panelReferences.contains(panel.id) {
                                    Image(systemName: "checkmark")
                                        .foregroundColor(.blue)
                                }
                            }
                        }
                    }
                } header: {
                    Text("Add to Tabs")
                } footer: {
                    Text("Panel will appear in all selected tabs")
                }
            }
            .navigationTitle(panel.config.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        isPresented = false
                    }
                }
            }
            .onAppear {
                // Initialize selected tabs
                selectedTabs = Set(tabManager.tabs.filter { $0.panelReferences.contains(panel.id) }.map { $0.id })
            }
        }
    }
    
    private func toggleTab(_ tab: UserTab) {
        if tab.panelReferences.contains(panel.id) {
            // Remove from tab
            tabManager.removePanel(panelId: panel.id, from: tab.id)
        } else {
            // Add to tab
            tabManager.addPanel(panelId: panel.id, to: tab.id)
        }
    }
}
