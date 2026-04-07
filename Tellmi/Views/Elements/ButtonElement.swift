//
//  ButtonElement.swift
//  Tellmi
//
//  Interactive button (configurable via JSON)
//

import SwiftUI

struct ButtonElement: View {
    let title: String
    let icon: String?
    let style: ButtonStyle
    let color: Color
    let action: () -> Void
    
    enum ButtonStyle {
        case filled
        case outlined
        case text
    }
    
    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let icon = icon {
                    Image(systemName: icon)
                }
                Text(title)
            }
            .font(.subheadline.weight(.medium))
            .foregroundColor(textColor)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(backgroundColor)
            .cornerRadius(8)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(borderColor, lineWidth: style == .outlined ? 1.5 : 0)
            )
        }
    }
    
    private var textColor: Color {
        switch style {
        case .filled: return .white
        case .outlined, .text: return color
        }
    }
    
    private var backgroundColor: Color {
        switch style {
        case .filled: return color
        case .outlined: return .clear
        case .text: return .clear
        }
    }
    
    private var borderColor: Color {
        style == .outlined ? color : .clear
    }
}

#Preview {
    VStack(spacing: 20) {
        ButtonElement(
            title: "Book Vacation",
            icon: "calendar",
            style: .filled,
            color: .blue,
            action: { print("Tapped") }
        )
        
        ButtonElement(
            title: "Add to Cart",
            icon: "cart",
            style: .outlined,
            color: .green,
            action: { print("Tapped") }
        )
        
        ButtonElement(
            title: "Learn More",
            icon: nil,
            style: .text,
            color: .secondary,
            action: { print("Tapped") }
        )
    }
    .padding()
}
