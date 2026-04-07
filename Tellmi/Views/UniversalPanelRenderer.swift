//
//  UniversalPanelRenderer.swift
//  Tellmi
//
//  Config-driven renderer - ANY layout from JSON element arrays.
//  NO HARDCODED LAYOUTS. Everything from AppletPanelConfig.
//

import SwiftUI

struct UniversalPanelRenderer: View {
    let panelId: UUID
    @ObservedObject var panelRegistry = PanelRegistry.shared
    
    private var panel: AppletPanel? {
        panelRegistry.panels[panelId]
    }
    
    var body: some View {
        guard let panel = panel else {
            return AnyView(Text("Panel not found"))
        }
        
        return AnyView(
            ZStack {
                // Background color
                if let bgColor = panel.config.styleConfig.backgroundColor {
                    Color(hex: bgColor)
                        .ignoresSafeArea()
                }
                
                // Main content
                content(for: panel)
                    .padding()
            }
            .cornerRadius(panel.config.styleConfig.cornerRadius ?? 16)
        )
    }
    
    // MARK: - Layout Rendering
    
    @ViewBuilder
    private func content(for panel: AppletPanel) -> some View {
        switch panel.config.displayConfig.layout {
        case .numeric:
            numericLayout(panel: panel)
        case .list:
            listLayout(panel: panel)
        case .grid:
            gridLayout(panel: panel)
        case .text:
            richContentLayout(panel: panel)
        default:
            Text("Layout type \(panel.config.displayConfig.layout.rawValue) not implemented yet")
                .foregroundColor(.secondary)
        }
    }
    
    // MARK: - Numeric Layout (Counters)
    
    @ViewBuilder
    private func numericLayout(panel: AppletPanel) -> some View {
        let currentValue = (panel.state.currentValue?.value as? Double)
            ?? (panel.state.currentValue?.value as? Int).map(Double.init)
            ?? 0
        let goalValue = (panel.config.dataBinding.goalValue?.value as? Double)
            ?? (panel.config.dataBinding.goalValue?.value as? Int).map(Double.init)
            ?? 100
        let progressFraction = min(currentValue / goalValue, 1.0)
        
        let panelColor = panel.config.color.flatMap { Color(hex: $0) } ?? .blue
        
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
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color.gray.opacity(0.2))
                    
                    RoundedRectangle(cornerRadius: 8)
                        .fill(panelColor)
                        .frame(width: geometry.size.width * progressFraction)
                }
            }
            .frame(height: 8)
            
            // Goal text
            Text("\(Int(currentValue)) / \(Int(goalValue)) \(panel.config.dataBinding.unit ?? "")")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding(.vertical, 20)
        .onTapGesture {
            incrementCounter(panel: panel, currentValue: currentValue)
        }
    }
    
    // MARK: - Rich Content Layout (Research Panels)
    
    @ViewBuilder
    private func richContentLayout(panel: AppletPanel) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // Title
                if !panel.config.title.isEmpty {
                    Text(panel.config.title)
                        .font(.title2)
                        .fontWeight(.bold)
                }
                
                // Subtitle/body
                if let subtitle = panel.config.subtitle {
                    Text(subtitle)
                        .font(.body)
                        .foregroundColor(.secondary)
                }
                
                // Elements (to be expanded)
                ForEach(panel.config.displayConfig.elements, id: \.binding) { element in
                    renderElement(element, panel: panel)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
    
    // MARK: - List Layout
    
    @ViewBuilder
    private func listLayout(panel: AppletPanel) -> some View {
        let calculatedHeight = calculateMinHeight(for: panel.config.displayConfig.elements)
        
        VStack(spacing: 12) {
            ForEach(panel.config.displayConfig.elements, id: \.binding) { element in
                renderElement(element, panel: panel)
            }
        }
        .frame(minHeight: calculatedHeight)
        .padding(.vertical, 20)
    }
    
    // MARK: - Height Calculation (Config-Driven)
    
    private func calculateMinHeight(for elements: [DisplayElement]) -> CGFloat {
        var totalHeight: CGFloat = 0
        let spacing: CGFloat = 12  // VStack spacing
        
        for (index, element) in elements.enumerated() {
            // Add spacing between elements (not before first)
            if index > 0 {
                totalHeight += spacing
            }
            
            // Add element height based on type and configured size
            switch element.type {
            case .ring:
                // Ring size from config, or default 140
                totalHeight += element.style?.size ?? 140
                
            case .barGraph:
                // Bar graph height from config, or default 150
                totalHeight += element.style?.size ?? 150
                
            case .lineGraph:
                // Line graph height from config, or default 120
                totalHeight += element.style?.size ?? 120
                
            case .progress:
                // Progress bar typically small
                totalHeight += 8
                
            case .spacer:
                // Spacer height from config, or default 16
                totalHeight += element.style?.size ?? 16
                
            case .separator:
                // Divider line (thin)
                totalHeight += 1
                
            case .text:
                // Text height depends on content, estimate 24 per line
                let lines = element.style?.lineLimit ?? 1
                totalHeight += CGFloat(lines) * 24
                
            case .number:
                // Number display (large font)
                let size = element.style?.size ?? 56
                totalHeight += size
                
            case .icon:
                // Icon size from config, or default 40
                totalHeight += element.style?.size ?? 40
                
            case .button:
                // Button height (standard iOS button)
                totalHeight += 44
                
            case .checkbox:
                // Checkbox row height
                totalHeight += 32
                
            case .image:
                // Image height from config, or default 200
                totalHeight += element.style?.size ?? 200
                
            case .line:
                // Horizontal line thickness
                totalHeight += element.style?.size ?? 2
            }
        }
        
        // Add minimum padding if no elements
        if totalHeight == 0 {
            totalHeight = 100
        }
        
        return totalHeight
    }
    
    // MARK: - Grid Layout
    
    @ViewBuilder
    private func gridLayout(panel: AppletPanel) -> some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                ForEach(panel.config.displayConfig.elements, id: \.binding) { element in
                    renderElement(element, panel: panel)
                }
            }
        }
    }
    
    // MARK: - Element Rendering
    
    @ViewBuilder
    private func renderElement(_ element: DisplayElement, panel: AppletPanel) -> some View {
        switch element.type {
        case .text:
            // Text content can be in binding OR data.content
            let content = element.data?["content"]?.value as? String ?? element.binding
            if !content.isEmpty {
                Text(content)
                    .font(.system(size: element.style?.size ?? 17, weight: fontWeight(element.style?.weight)))
                    .foregroundColor(element.style?.color.flatMap { Color(hex: $0) } ?? .primary)
            }
            
        case .number:
            if let value = panel.state.currentValue?.value as? Double {
                Text("\(Int(value))")
                    .font(.system(size: element.style?.size ?? 24, weight: .bold))
                    .foregroundColor(element.style?.color.flatMap { Color(hex: $0) } ?? .primary)
            }
            
        case .icon:
            if !element.binding.isEmpty {
                Image(systemName: element.binding)
                    .font(.system(size: element.style?.size ?? 24))
                    .foregroundColor(element.style?.color.flatMap { Color(hex: $0) } ?? .primary)
            }
            
        case .progress:
            let currentValue = (panel.state.currentValue?.value as? Double) ?? 0
            let goalValue = (panel.config.dataBinding.goalValue?.value as? Double) ?? 100
            ProgressView(value: currentValue, total: goalValue)
                .progressViewStyle(.linear)
            
        case .ring:
            renderRing(element, panel: panel)
            
        case .barGraph:
            renderBarGraph(element, panel: panel)
            
        case .line:
            renderLine(element)
            
        case .button:
            renderButton(element)
            
        case .checkbox:
            renderCheckbox(element, panel: panel)
            
        case .spacer:
            Spacer()
                .frame(height: element.style?.size ?? 16)
            
        case .separator:
            Divider()
                .padding(.vertical, 4)
            
        default:
            Text("Element type \(element.type.rawValue) not implemented")
                .font(.caption)
                .foregroundColor(.secondary)
        }
    }
    
    // MARK: - Complex Element Renderers
    
    @ViewBuilder
    private func renderRing(_ element: DisplayElement, panel: AppletPanel) -> some View {
        let current = (panel.state.currentValue?.value as? Double) ?? 0
        let goal = (panel.config.dataBinding.goalValue?.value as? Double) ?? 100
        let color = element.style?.color.flatMap { Color(hex: $0) } ?? .blue
        let size = element.style?.size ?? 120
        
        RingElement(
            current: current,
            goal: goal,
            color: color,
            size: size,
            lineWidth: size * 0.1,
            showText: true
        )
        .onTapGesture {
            // Make ring interactive - increment on tap
            incrementCounter(panel: panel, currentValue: current)
        }
    }
    
    @ViewBuilder
    private func renderBarGraph(_ element: DisplayElement, panel: AppletPanel) -> some View {
        // Parse data from element.data
        let result = parseBarGraphData(element)
        
        switch result {
        case .success(let bars):
            let color = element.style?.color.flatMap { Color(hex: $0) } ?? .green
            let showAverage = (element.data?["showAverage"]?.value as? Bool) ?? false
            
            BarGraphElement(
                data: bars,
                color: color,
                showAverage: showAverage,
                height: element.style?.size ?? 150
            )
        case .failure(let error):
            Text("BarGraph: \(error)")
                .font(.caption)
                .foregroundColor(.red)
        }
    }
    
    private enum BarGraphParseResult {
        case success([BarData])
        case failure(String)
    }
    
    private func parseBarGraphData(_ element: DisplayElement) -> BarGraphParseResult {
        guard let dataDict = element.data else {
            print("❌ BarGraph: No data dict")
            return .failure("No data")
        }
        
        guard let barsValue = dataDict["bars"] else {
            print("❌ BarGraph: No bars key in dict")
            return .failure("No bars key")
        }
        
        print("🔍 BarGraph: barsValue type = \(type(of: barsValue))")
        print("🔍 BarGraph: barsValue.value type = \(type(of: barsValue.value))")
        
        // AnyCodable.value returns the wrapped value
        // Try casting as [[String: AnyCodable]] first
        if let barsArray = barsValue.value as? [[String: AnyCodable]] {
            print("✅ Cast as [[String: AnyCodable]], count: \(barsArray.count)")
            let bars = barsArray.compactMap { dict -> BarData? in
                guard let label = dict["label"]?.value as? String,
                      let value = dict["value"]?.value as? Double else {
                    print("⚠️ Failed to parse bar from AnyCodable dict")
                    return nil
                }
                return BarData(label: label, value: value)
            }
            print("✅ Parsed \(bars.count) bars from AnyCodable")
            if bars.isEmpty {
                return .failure("Empty bars array (AnyCodable)")
            }
            return .success(bars)
        }
        
        // Try as [[String: Any]]
        if let barsArray = barsValue.value as? [[String: Any]] {
            print("✅ Cast as [[String: Any]], count: \(barsArray.count)")
            let bars = barsArray.compactMap { dict -> BarData? in
                guard let label = dict["label"] as? String else {
                    print("⚠️ No label in dict: \(dict)")
                    return nil
                }
                
                // Handle both Int and Double for value
                let value: Double
                if let doubleValue = dict["value"] as? Double {
                    value = doubleValue
                } else if let intValue = dict["value"] as? Int {
                    value = Double(intValue)
                } else {
                    print("⚠️ Value not Int or Double: \(dict["value"] ?? "nil")")
                    return nil
                }
                
                return BarData(label: label, value: value)
            }
            print("✅ Parsed \(bars.count) bars from Any")
            if bars.isEmpty {
                return .failure("Empty bars array (Any)")
            }
            return .success(bars)
        }
        
        // Try as [Any] and manually parse
        if let barsArray = barsValue.value as? [Any] {
            print("✅ Cast as [Any], count: \(barsArray.count)")
            let bars = barsArray.compactMap { item -> BarData? in
                if let dict = item as? [String: Any],
                   let label = dict["label"] as? String,
                   let value = dict["value"] as? Double {
                    return BarData(label: label, value: value)
                }
                print("⚠️ Failed to parse bar from Any item: \(item)")
                return nil
            }
            print("✅ Parsed \(bars.count) bars from [Any]")
            if !bars.isEmpty {
                return .success(bars)
            }
            return .failure("Empty bars from [Any]")
        }
        
        print("❌ All casting attempts failed. Type: \(type(of: barsValue.value))")
        return .failure("Type: \(type(of: barsValue.value))")
    }
    
    @ViewBuilder
    private func renderLine(_ element: DisplayElement) -> some View {
        let styleStr = element.style?.lineStyle ?? "solid"
        let lineStyle: LineElement.LineStyle = {
            switch styleStr {
            case "dotted": return .dotted
            case "dashed": return .dashed
            default: return .solid
            }
        }()
        let color = element.style?.color.flatMap { Color(hex: $0) } ?? .gray
        let width = element.style?.size ?? 1
        
        LineElement(
            style: lineStyle,
            color: color,
            width: width,
            vertical: false
        )
    }
    
    @ViewBuilder
    private func renderButton(_ element: DisplayElement) -> some View {
        let color = element.style?.color.flatMap { Color(hex: $0) } ?? .blue
        
        ButtonElement(
            title: element.binding,
            icon: element.data?["icon"]?.value as? String,
            style: .filled,
            color: color,
            action: {
                print("Button tapped: \(element.binding)")
                // TODO: Handle button actions via config
            }
        )
    }
    
    @ViewBuilder
    private func renderCheckbox(_ element: DisplayElement, panel: AppletPanel) -> some View {
        // Check if this item is checked (store in panel state)
        let isChecked = (element.data?["checked"]?.value as? Bool) ?? false
        let color = element.style?.color.flatMap { Color(hex: $0) } ?? .blue
        
        CheckboxElement(
            text: element.binding,
            isChecked: isChecked,
            color: color,
            onToggle: {
                // TODO: Update panel state with checkbox toggle
                print("Checkbox toggled: \(element.binding)")
            }
        )
    }
    
    // MARK: - Helper Functions
    
    private func fontWeight(_ weight: String?) -> Font.Weight {
        guard let weight = weight?.lowercased() else { return .regular }
        switch weight {
        case "bold": return .bold
        case "semibold": return .semibold
        case "medium": return .medium
        case "light": return .light
        case "thin": return .thin
        default: return .regular
        }
    }
    
    // MARK: - Actions
    
    private func incrementCounter(panel: AppletPanel, currentValue: Double) {
        guard panel.config.interactionConfig.tapAction == .increment else { return }
        
        let incrementBy = panel.config.dataBinding.incrementAmount ?? 1.0
        let goalValue = (panel.config.dataBinding.goalValue?.value as? Double) ?? 100
        let newValue = currentValue + incrementBy
        
        var updatedState = panel.state
        updatedState.currentValue = AnyCodable(newValue)
        updatedState.lastUpdate = Date()
        
        panelRegistry.updateState(panelId: panelId, state: updatedState)
        
        // Celebration on goal
        if currentValue < goalValue && newValue >= goalValue {
            NotificationCenter.default.post(name: .celebrationTriggered, object: nil)
        }
    }
}
