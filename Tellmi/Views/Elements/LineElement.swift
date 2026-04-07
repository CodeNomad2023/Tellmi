//
//  LineElement.swift
//  Tellmi
//
//  Simple line (solid/dotted) for overlays or separators
//

import SwiftUI

struct LineElement: View {
    let style: LineStyle
    let color: Color
    let width: CGFloat
    let vertical: Bool
    
    enum LineStyle {
        case solid
        case dotted
        case dashed
    }
    
    var body: some View {
        if vertical {
            Rectangle()
                .fill(color)
                .frame(width: width)
                .overlay(dashOverlay)
        } else {
            Rectangle()
                .fill(color)
                .frame(height: width)
                .overlay(dashOverlay)
        }
    }
    
    @ViewBuilder
    private var dashOverlay: some View {
        if style != .solid {
            Path { path in
                if vertical {
                    path.move(to: CGPoint(x: width/2, y: 0))
                    path.addLine(to: CGPoint(x: width/2, y: 1000))
                } else {
                    path.move(to: CGPoint(x: 0, y: width/2))
                    path.addLine(to: CGPoint(x: 1000, y: width/2))
                }
            }
            .stroke(
                style: StrokeStyle(
                    lineWidth: width,
                    dash: style == .dotted ? [2, 4] : [8, 4]
                )
            )
            .foregroundColor(color)
        }
    }
}

#Preview {
    VStack(spacing: 20) {
        LineElement(style: .solid, color: .blue, width: 2, vertical: false)
        LineElement(style: .dotted, color: .green, width: 2, vertical: false)
        LineElement(style: .dashed, color: .red, width: 2, vertical: false)
        
        HStack(spacing: 20) {
            LineElement(style: .solid, color: .blue, width: 2, vertical: true)
                .frame(height: 100)
            LineElement(style: .dotted, color: .green, width: 2, vertical: true)
                .frame(height: 100)
            LineElement(style: .dashed, color: .red, width: 2, vertical: true)
                .frame(height: 100)
        }
    }
    .padding()
}
