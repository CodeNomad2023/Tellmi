//
//  CounterPanelView.swift
//  Tellmi
//
//  Counter panel (water, coffee, steps, etc).
//

import SwiftUI

struct CounterPanelView: View {
    let panelId: UUID  // Just pass ID, always fetch from registry
    @ObservedObject var panelRegistry = PanelRegistry.shared
    
    // Always fetch CURRENT panel from registry
    private var panel: AppletPanel? {
        panelRegistry.panels[panelId]
    }
    
    private var currentValue: Double {
        guard let panel = panel else { return 0 }
        return (panel.state.currentValue?.value as? Double) 
            ?? (panel.state.currentValue?.value as? Int).map(Double.init)
            ?? 0
    }
    
    private var goalValue: Double {
        guard let panel = panel else { return 100 }
        return (panel.config.dataBinding.goalValue?.value as? Double)
            ?? (panel.config.dataBinding.goalValue?.value as? Int).map(Double.init)
            ?? 100
    }
    
    private var progressFraction: Double {
        guard goalValue > 0 else { return 0 }
        return min(currentValue / goalValue, 1.0)
    }
    
    private var panelColor: Color {
        guard let panel = panel else { return .blue }
        if let hex = panel.config.color {
            return Color(hex: hex)
        }
        return .blue
    }
    
    var body: some View {
        guard let panel = panel else {
            return AnyView(Text("Panel not found"))
        }
        
        return AnyView(
            VStack(spacing: 16) {
                // Icon
                if let icon = panel.config.icon {
                    Image(systemName: icon)
                        .font(.system(size: 40))
                        .foregroundColor(panelColor)
                }
                
                // Title
                Text(panel.config.title)
                    .font(.headline)
                    .foregroundColor(.primary)
                
                // Value
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("\(Int(currentValue))")
                        .font(.system(size: 56, weight: .bold, design: .rounded))
                        .foregroundColor(panelColor)
                    
                    if let unit = panel.config.dataBinding.unit {
                        Text(unit)
                            .font(.title2)
                            .foregroundColor(.secondary)
                    }
                }
                
                // Progress bar
                GeometryReader { geometry in
                    ZStack(alignment: .leading) {
                        // Background
                        RoundedRectangle(cornerRadius: 8)
                            .fill(Color.gray.opacity(0.2))
                        
                        // Progress
                        RoundedRectangle(cornerRadius: 8)
                            .fill(panelColor)
                            .frame(width: geometry.size.width * progressFraction)
                    }
                }
                .frame(height: 8)
                .padding(.horizontal)
                
                // Goal text
                Text("\(Int(currentValue)) / \(Int(goalValue)) \(panel.config.dataBinding.unit ?? "")")
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                // Control buttons
                HStack(spacing: 20) {
                    // Decrement button
                    Button(action: { decrementCounter() }) {
                        Image(systemName: "minus.circle.fill")
                            .font(.title2)
                            .foregroundColor(currentValue > 0 ? panelColor : .gray.opacity(0.3))
                    }
                    .disabled(currentValue <= 0)
                    
                    // Increment button (keep tap gesture too for convenience)
                    Button(action: { incrementCounter() }) {
                        Image(systemName: "plus.circle.fill")
                            .font(.title2)
                            .foregroundColor(panelColor)
                    }
                    
                    // Reset button
                    Button(action: { resetCounter() }) {
                        Image(systemName: "arrow.counterclockwise.circle")
                            .font(.title2)
                            .foregroundColor(currentValue > 0 ? .secondary : .gray.opacity(0.3))
                    }
                    .disabled(currentValue <= 0)
                }
                .padding(.top, 8)
            }
            .padding(.vertical, 20)
            .contentShape(Rectangle())
            .onTapGesture {
                // Keep tap-anywhere-to-increment for convenience
                if panel.config.interactionConfig.tapAction == .increment {
                    incrementCounter()
                }
            }
        )
    }
    
    private func incrementCounter() {
        guard let panel = panel else { return }
        let oldValue = currentValue
        var updatedState = panel.state
        let incrementBy = panel.config.dataBinding.incrementAmount ?? 1.0
        let newValue = currentValue + incrementBy
        updatedState.currentValue = AnyCodable(newValue)
        updatedState.lastUpdate = Date()
        
        panelRegistry.updateState(panelId: panelId, state: updatedState)
        
        // Trigger celebration ONLY when crossing the goal threshold (not after)
        if oldValue < goalValue && newValue >= goalValue {
            NotificationCenter.default.post(name: .celebrationTriggered, object: nil)
        }
        
        // Light haptic feedback
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.impactOccurred()
        
        print("💧 Counter incremented: \(newValue) / \(goalValue)")
    }
    
    private func decrementCounter() {
        guard let panel = panel, currentValue > 0 else { return }
        var updatedState = panel.state
        let decrementBy = panel.config.dataBinding.incrementAmount ?? 1.0
        let newValue = max(0, currentValue - decrementBy)
        updatedState.currentValue = AnyCodable(newValue)
        updatedState.lastUpdate = Date()
        
        panelRegistry.updateState(panelId: panelId, state: updatedState)
        
        // Light haptic feedback
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.impactOccurred()
        
        print("➖ Counter decremented: \(newValue) / \(goalValue)")
    }
    
    private func resetCounter() {
        guard let panel = panel, currentValue > 0 else { return }
        var updatedState = panel.state
        updatedState.currentValue = AnyCodable(0.0)
        updatedState.lastUpdate = Date()
        
        panelRegistry.updateState(panelId: panelId, state: updatedState)
        
        // Medium haptic feedback (slightly stronger for reset)
        let generator = UIImpactFeedbackGenerator(style: .medium)
        generator.impactOccurred()
        
        print("🔄 Counter reset to 0")
    }
}

// MARK: - Notification

extension Notification.Name {
    static let celebrationTriggered = Notification.Name("celebrationTriggered")
}

#Preview {
    let config = AppletPanelConfig(
        type: .counter,
        title: "Water Intake",
        displayConfig: DisplayConfig(layout: .numeric),
        dataBinding: DataBinding(
            source: .manual,
            namespace: "water.daily",
            currentValue: AnyCodable(48),
            goalValue: AnyCodable(64),
            unit: "oz"
        )
    )
    var panel = AppletPanel(config: config)
    panel.config.icon = "drop.fill"
    panel.config.color = "#007AFF"
    
    return CounterPanelView(panelId: panel.id)
        .padding()
        .background(Color(.systemBackground))
        .onAppear {
            // Register panel for preview
            PanelRegistry.shared.register(panel: panel)
        }
}
