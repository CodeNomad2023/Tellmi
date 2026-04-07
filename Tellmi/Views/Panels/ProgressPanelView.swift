//
//  ProgressPanelView.swift
//  Tellmi
//
//  Progress/habit panel.
//

import SwiftUI

struct ProgressPanelView: View {
    let panel: AppletPanel
    
    var body: some View {
        VStack(spacing: 12) {
            Text(panel.config.title)
                .font(.headline)
            
            Text("Progress panel - coming soon")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding()
    }
}
