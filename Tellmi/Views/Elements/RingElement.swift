//
//  RingElement.swift
//  Tellmi
//
//  Circular progress ring (configurable via JSON)
//

import SwiftUI

struct RingElement: View {
    let current: Double
    let goal: Double
    let color: Color
    let size: CGFloat
    let lineWidth: CGFloat
    let showText: Bool
    
    private var progress: Double {
        guard goal > 0 else { return 0 }
        return min(current / goal, 1.0)
    }
    
    var body: some View {
        ZStack {
            // Background ring
            Circle()
                .stroke(Color.gray.opacity(0.2), lineWidth: lineWidth)
            
            // Progress ring
            Circle()
                .trim(from: 0, to: progress)
                .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.spring(response: 0.6, dampingFraction: 0.7), value: progress)
            
            // Center text
            if showText {
                VStack(spacing: 4) {
                    Text("\(Int(current))")
                        .font(.system(size: size * 0.3, weight: .bold, design: .rounded))
                        .foregroundColor(color)
                    
                    Text("/ \(Int(goal))")
                        .font(.system(size: size * 0.15, weight: .medium))
                        .foregroundColor(.secondary)
                }
            }
        }
        .frame(width: size, height: size)
    }
}

#Preview {
    VStack(spacing: 40) {
        RingElement(
            current: 7842,
            goal: 10000,
            color: .green,
            size: 120,
            lineWidth: 12,
            showText: true
        )
        
        RingElement(
            current: 48,
            goal: 64,
            color: .blue,
            size: 100,
            lineWidth: 10,
            showText: true
        )
    }
    .padding()
}
