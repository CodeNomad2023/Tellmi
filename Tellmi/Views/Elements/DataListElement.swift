//
//  DataListElement.swift
//  Tellmi
//
//  Generic data list - works for email, calendar, tasks, files, contacts
//

import SwiftUI

struct DataListElement: View {
    let items: [Any]
    let template: RowTemplate
    let emptyIcon: String
    let emptyMessage: String
    let onLoadMore: (() -> Void)?
    let hasMore: Bool
    let isLoading: Bool
    
    init(
        items: [Any],
        template: RowTemplate,
        emptyIcon: String = "tray",
        emptyMessage: String = "No items",
        onLoadMore: (() -> Void)? = nil,
        hasMore: Bool = false,
        isLoading: Bool = false
    ) {
        self.items = items
        self.template = template
        self.emptyIcon = emptyIcon
        self.emptyMessage = emptyMessage
        self.onLoadMore = onLoadMore
        self.hasMore = hasMore
        self.isLoading = isLoading
    }
    
    var body: some View {
        if items.isEmpty && !isLoading {
            // Empty state
            VStack(spacing: 8) {
                Image(systemName: emptyIcon)
                    .font(.largeTitle)
                    .foregroundColor(.gray.opacity(0.5))
                Text(emptyMessage)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 40)
        } else {
            // List
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(items.indices, id: \.self) { index in
                        DataListRow(
                            item: items[index],
                            template: template
                        )
                        .padding(.horizontal, 4)
                    }
                    
                    // Load more button
                    if hasMore && !isLoading {
                        Button(action: {
                            onLoadMore?()
                        }) {
                            HStack {
                                Spacer()
                                Text("Load more")
                                    .font(.caption)
                                    .foregroundColor(.blue)
                                Image(systemName: "arrow.down.circle")
                                    .font(.caption)
                                    .foregroundColor(.blue)
                                Spacer()
                            }
                            .padding(.vertical, 8)
                        }
                        .buttonStyle(.plain)
                    }
                    
                    if isLoading {
                        HStack {
                            Spacer()
                            ProgressView()
                                .scaleEffect(0.8)
                            Spacer()
                        }
                        .padding(.vertical, 8)
                    }
                }
            }
        }
    }
}

struct DataListRow: View {
    let item: Any
    let template: RowTemplate
    
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            // Avatar circle
            if let avatarField = template.avatar {
                let avatarText = TemplateParser.extractValue(from: item, field: avatarField)
                Circle()
                    .fill(Color.blue.opacity(0.2))
                    .frame(width: 36, height: 36)
                    .overlay(
                        Text(avatarText)
                            .font(.caption)
                            .fontWeight(.semibold)
                            .foregroundColor(.blue)
                    )
            } else if let iconField = template.icon {
                let iconName = TemplateParser.extractValue(from: item, field: iconField)
                let iconColor = template.iconColor.map { TemplateParser.extractValue(from: item, field: $0) } ?? "#007AFF"
                
                Image(systemName: iconName)
                    .font(.title3)
                    .foregroundColor(Color(hex: iconColor) ?? .blue)
                    .frame(width: 36, height: 36)
            }
            
            // Content
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(TemplateParser.extractValue(from: item, field: template.title))
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .lineLimit(1)
                    
                    Spacer()
                    
                    if let metaField = template.meta {
                        Text(TemplateParser.extractValue(from: item, field: metaField))
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                }
                
                if let subtitleField = template.subtitle {
                    Text(TemplateParser.extractValue(from: item, field: subtitleField))
                        .font(.caption)
                        .foregroundColor(.primary)
                        .lineLimit(2)
                }
                
                if let detailField = template.detail {
                    Text(TemplateParser.extractValue(from: item, field: detailField))
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
            }
            
            Spacer()
        }
        .padding(.vertical, 4)
    }
}
