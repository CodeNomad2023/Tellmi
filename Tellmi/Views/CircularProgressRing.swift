//
//  CircularProgressRing.swift
//  Tellmi
//
//  Circular progress indicator for ring-style counters
//

import SwiftUI

struct CircularProgressRing: View {
    let progress: Double  // Can exceed 1.0 for multiple laps
    let lineWidth: CGFloat
    let color: Color
    let value: String
    let goal: String
    
    var body: some View {
        GeometryReader { geometry in
            let size = min(geometry.size.width, geometry.size.height)
            
            ZStack {
                // Background ring
                Circle()
                    .stroke(color.opacity(0.2), lineWidth: lineWidth)
                    .frame(width: size, height: size)
                
                // First lap (0 to 1.0) - gradient from dark to bright
                if progress > 0 {
                    Circle()
                        .trim(from: 0, to: min(progress, 1.0))
                        .stroke(
                            AngularGradient(
                                gradient: Gradient(colors: [
                                    color.opacity(0.7),
                                    color,
                                    color.opacity(1.0),
                                    brighterColor(color)
                                ]),
                                center: .center,
                                startAngle: .degrees(0),
                                endAngle: .degrees(360)
                            ),
                            style: StrokeStyle(
                                lineWidth: lineWidth,
                                lineCap: .round
                            )
                        )
                        .frame(width: size, height: size)
                        .rotationEffect(.degrees(-90))
                        .animation(.spring(response: 0.3, dampingFraction: 0.6), value: progress)
                }
                
                // Second lap overlay (1.0+) - shifted gradient to show clear overlap
                if progress > 1.0 {
                    let overlapProgress = progress - 1.0
                    Circle()
                        .trim(from: 0, to: overlapProgress)
                        .stroke(
                            AngularGradient(
                                gradient: Gradient(colors: [
                                    brighterColor(color).opacity(0.8),
                                    brighterColor(color),
                                    brighterColor(color).opacity(0.9)
                                ]),
                                center: .center,
                                startAngle: .degrees(0),
                                endAngle: .degrees(360)
                            ),
                            style: StrokeStyle(
                                lineWidth: lineWidth,
                                lineCap: .round
                            )
                        )
                        .frame(width: size, height: size)
                        .rotationEffect(.degrees(-90))
                        .animation(.spring(response: 0.3, dampingFraction: 0.6), value: progress)
                }
                
                // Center value
                VStack(spacing: 4) {
                    Text(value)
                        .font(.system(size: min(size * 0.3, 48), weight: .bold, design: .rounded))
                        .foregroundColor(color)
                    
                    Text("/ \(goal)")
                        .font(.system(size: min(size * 0.1, 16), weight: .regular))
                        .foregroundColor(color.opacity(0.7))
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
        .aspectRatio(1, contentMode: .fit)  // Keep square aspect ratio
    }
    
    // Helper to make color brighter for goal overflow (Apple Fitness style)
    private func brighterColor(_ color: Color) -> Color {
        // Convert Color to UIColor, adjust brightness, convert back
        let uiColor = UIColor(color)
        var hue: CGFloat = 0
        var saturation: CGFloat = 0
        var brightness: CGFloat = 0
        var alpha: CGFloat = 0
        
        uiColor.getHue(&hue, saturation: &saturation, brightness: &brightness, alpha: &alpha)
        
        // Increase brightness by 20% and saturation slightly
        let newBrightness = min(brightness + 0.2, 1.0)
        let newSaturation = min(saturation + 0.1, 1.0)
        
        return Color(hue: Double(hue), saturation: Double(newSaturation), brightness: Double(newBrightness))
    }
}

#Preview {
    VStack(spacing: 20) {
        // Normal progress (75%)
        CircularProgressRing(
            progress: 0.75,
            lineWidth: 16,
            color: .blue,
            value: "48",
            goal: "64"
        )
        .frame(width: 160, height: 160)
        
        // Goal exceeded (125% - shows overlap)
        CircularProgressRing(
            progress: 1.25,
            lineWidth: 16,
            color: Color(red: 0.13, green: 0.78, blue: 0.35),  // Green
            value: "80",
            goal: "64"
        )
        .frame(width: 160, height: 160)
    }
    .padding()
}
