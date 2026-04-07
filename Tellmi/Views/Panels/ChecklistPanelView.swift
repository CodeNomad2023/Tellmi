//
//  ChecklistPanelView.swift
//  Tellmi
//
//  Checklist panel.
//

import SwiftUI

struct ChecklistPanelView: View {
    let panel: AppletPanel
    
    var body: some View {
        VStack(spacing: 12) {
            Text(panel.config.title)
                .font(.headline)
            
            Text("Checklist panel - coming soon")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding()
    }
}
