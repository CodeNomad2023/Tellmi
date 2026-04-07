//
//  BarGraphElement.swift
//  Tellmi
//
//  Vertical bar chart (configurable via JSON)
//

import SwiftUI

struct BarGraphElement: View {
    let data: [BarData]
    let color: Color
    let showAverage: Bool
    let height: CGFloat
    
    private var maxValue: Double {
        data.map { $0.value }.max() ?? 1
    }
    
    private var average: Double {
        guard !data.isEmpty else { return 0 }
        return data.map { $0.value }.reduce(0, +) / Double(data.count)
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Graph
            ZStack(alignment: .bottom) {
                // Average line
                if showAverage && maxValue > 0 {
                    let avgPosition = (average / maxValue) * height
                    Path { path in
                        path.move(to: CGPoint(x: 0, y: height - avgPosition))
                        path.addLine(to: CGPoint(x: CGFloat(data.count) * 40, y: height - avgPosition))
                    }
                    .stroke(style: StrokeStyle(lineWidth: 1, dash: [5, 3]))
                    .foregroundColor(color.opacity(0.5))
                }
                
                // Bars
                HStack(alignment: .bottom, spacing: 8) {
                    ForEach(data) { bar in
                        VStack(spacing: 4) {
                            // Bar
                            RoundedRectangle(cornerRadius: 4)
                                .fill(color)
                                .frame(
                                    width: 32,
                                    height: maxValue > 0 ? (bar.value / maxValue) * height : 0
                                )
                                .animation(.spring(response: 0.6, dampingFraction: 0.7), value: bar.value)
                            
                            // Label
                            Text(bar.label)
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                    }
                }
            }
            .frame(height: height)
        }
    }
}

struct BarData: Identifiable, Codable {
    let id: UUID
    let label: String
    let value: Double
    
    init(id: UUID = UUID(), label: String, value: Double) {
        self.id = id
        self.label = label
        self.value = value
    }
}

#Preview {
    VStack {
        BarGraphElement(
            data: [
                BarData(label: "Mon", value: 8500),
                BarData(label: "Tue", value: 9200),
                BarData(label: "Wed", value: 7800),
                BarData(label: "Thu", value: 10500),
                BarData(label: "Fri", value: 9800),
                BarData(label: "Sat", value: 12000),
                BarData(label: "Sun", value: 8900)
            ],
            color: .green,
            showAverage: true,
            height: 150
        )
        .padding()
    }
}
