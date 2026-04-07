//
//  PanelRenderer.swift
//  Tellmi
//
//  Routes panel rendering to type-specific views.
//

import SwiftUI

struct PanelRenderer: View {
    let panel: AppletPanel
    
    // Static registry of all available renderers
    private static let renderers: [String: (AppletPanel) -> AnyView] = [
        // Microsoft panels
        "email": { AnyView(EmailPanelView(panel: $0)) },
        "calendar.microsoft": { AnyView(CalendarPanelView(panel: $0)) },
        "onedrive": { AnyView(OneDrivePanelView(panel: $0)) },
        
        // Apple panels
        "calendar.apple": { AnyView(AppleCalendarPanelView(panel: $0)) },
        "reminders": { AnyView(AppleRemindersPanelView(panel: $0)) },
        "health.steps": { AnyView(HealthKitPanelView(panel: $0)) },
        
        // Universal panels
        "counter": { AnyView(UniversalPanelRenderer(panelId: $0.id)) },
        "text": { AnyView(UniversalPanelRenderer(panelId: $0.id)) },
        "progress": { AnyView(ProgressPanelView(panel: $0)) },
        "checklist": { AnyView(ChecklistPanelView(panel: $0)) },
        
        // Fallback
        "generic": { AnyView(GenericPanelView(panel: $0)) }
    ]
    
    var body: some View {
        renderPanel()
    }
    
    @ViewBuilder
    private func renderPanel() -> some View {
        let rendererType = panel.config.rendererType ?? inferRendererType()
        
        if let renderer = Self.renderers[rendererType] {
            renderer(panel)
        } else {
            // Fallback for unknown types
            Self.renderers["generic"]!(panel)
        }
    }
    
    // Temporary migration helper (remove after all panels updated)
    private func inferRendererType() -> String {
        let type = panel.config.type
        let hasAccount = panel.config.accountId != nil
        
        switch type {
        case .email:
            return "email"
        case .onedrive:
            return "onedrive"
        case .calendar:
            return hasAccount ? "calendar.microsoft" : "calendar.apple"
        case .tasks:
            return hasAccount ? "tasks.microsoft" : "reminders"
        case .health:
            return "health.steps"
        case .counter, .text, .quote:
            return "counter"
        case .progress:
            return "progress"
        case .checklist:
            return "checklist"
        default:
            return "generic"
        }
    }
}

// MARK: - Generic Fallback

struct GenericPanelView: View {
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
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            
            Text("Panel type: \(panel.config.type.rawValue)")
                .font(.caption)
                .foregroundColor(.secondary)
                .padding(.top, 8)
        }
        .padding()
    }
}

#Preview {
    let config = AppletPanelConfig(
        type: .custom,
        title: "Custom Panel",
        displayConfig: DisplayConfig(layout: .auto),
        dataBinding: DataBinding(source: .manual, namespace: "custom.data")
    )
    let panel = AppletPanel(config: config)
    return PanelRenderer(panel: panel)
        .padding()
}
