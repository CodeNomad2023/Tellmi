//
//  CheckboxElement.swift
//  Tellmi
//
//  Checkbox item (configurable via JSON)
//

import SwiftUI

struct CheckboxElement: View {
    let text: String
    let isChecked: Bool
    let color: Color
    let onToggle: () -> Void
    
    var body: some View {
        Button(action: {
            onToggle()
            // Haptic feedback
            let generator = UIImpactFeedbackGenerator(style: .light)
            generator.impactOccurred()
        }) {
            HStack(spacing: 12) {
                // Checkbox
                ZStack {
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(isChecked ? color : Color.gray.opacity(0.3), lineWidth: 2)
                        .frame(width: 24, height: 24)
                    
                    if isChecked {
                        Image(systemName: "checkmark")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(color)
                            .transition(.scale.combined(with: .opacity))
                    }
                }
                .animation(.spring(response: 0.3, dampingFraction: 0.6), value: isChecked)
                
                // Text
                Text(text)
                    .font(.body)
                    .foregroundColor(isChecked ? .secondary : .primary)
                    .strikethrough(isChecked, color: .secondary)
                
                Spacer()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    VStack(alignment: .leading, spacing: 16) {
        CheckboxElement(
            text: "Book flights to Bali",
            isChecked: true,
            color: .blue,
            onToggle: {}
        )
        
        CheckboxElement(
            text: "Reserve hotel in Ubud",
            isChecked: false,
            color: .blue,
            onToggle: {}
        )
        
        CheckboxElement(
            text: "Get travel insurance",
            isChecked: false,
            color: .blue,
            onToggle: {}
        )
    }
    .padding()
}
