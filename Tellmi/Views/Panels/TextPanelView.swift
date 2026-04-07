//
//  TextPanelView.swift
//  Tellmi
//
//  Text/quote panel.
//

import SwiftUI

struct TextPanelView: View {
    let panel: AppletPanel
    
    var body: some View {
        VStack(spacing: 12) {
            if let icon = panel.config.icon {
                Image(systemName: icon)
                    .font(.largeTitle)
                    .foregroundColor(.secondary)
            }
            
            Text(panel.config.title)
                .font(.headline)
            
            if let subtitle = panel.config.subtitle {
                Text(subtitle)
                    .font(.body)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .padding()
    }
}
