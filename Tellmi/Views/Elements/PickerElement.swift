//
//  PickerElement.swift
//  Tellmi
//
//  Generic horizontal picker (email folders, calendar views, task lists, etc)
//

import SwiftUI

struct PickerElement: View {
    let options: [PickerOption]
    @Binding var selectedId: String
    let showBadges: Bool
    
    init(options: [PickerOption], selectedId: Binding<String>, showBadges: Bool = true) {
        self.options = options
        self._selectedId = selectedId
        self.showBadges = showBadges
    }
    
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(options) { option in
                    Button(action: {
                        selectedId = option.id
                    }) {
                        HStack(spacing: 4) {
                            Text(option.label)
                                .font(.caption)
                                .fontWeight(isSelected(option) ? .semibold : .regular)
                            
                            if showBadges, let badge = option.badge, badge > 0 {
                                Text("\(badge)")
                                    .font(.caption2)
                                    .padding(.horizontal, 4)
                                    .padding(.vertical, 2)
                                    .background(Color.blue)
                                    .foregroundColor(.white)
                                    .clipShape(Capsule())
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(isSelected(option) ? Color.blue.opacity(0.2) : Color(.systemGray6))
                        .foregroundColor(isSelected(option) ? .blue : .primary)
                        .cornerRadius(16)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .frame(height: 36)
    }
    
    private func isSelected(_ option: PickerOption) -> Bool {
        option.id == selectedId
    }
}

struct PickerOption: Identifiable, Codable {
    let id: String
    let label: String
    let badge: Int?
    
    init(id: String, label: String, badge: Int? = nil) {
        self.id = id
        self.label = label
        self.badge = badge
    }
}
