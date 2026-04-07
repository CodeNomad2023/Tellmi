//
//  PanelDetailView.swift
//  Tellmi
//
//  Full-screen panel detail (settings, history, etc).
//

import SwiftUI

struct PanelDetailView: View {
    let panel: AppletPanel
    @Environment(\.dismiss) var dismiss
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    // Panel preview
                    PanelRenderer(panel: panel)
                        .padding()
                        .background(Color(.secondarySystemBackground))
                        .cornerRadius(16)
                    
                    // Metadata
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Details")
                            .font(.headline)
                        
                        DetailRow(label: "Type", value: panel.config.type.rawValue.capitalized)
                        DetailRow(label: "Created", value: panel.createdAt.formatted(date: .abbreviated, time: .shortened))
                        DetailRow(label: "Updated", value: panel.updatedAt.formatted(date: .abbreviated, time: .shortened))
                        DetailRow(label: "Data Source", value: "\(panel.config.dataBinding.source)")
                        DetailRow(label: "Namespace", value: panel.dataNamespace)
                    }
                    
                    // TODO: History, configuration editing, export
                }
                .padding()
            }
            .navigationTitle(panel.config.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }
}

struct DetailRow: View {
    let label: String
    let value: String
    
    var body: some View {
        HStack {
            Text(label)
                .foregroundColor(.secondary)
            Spacer()
            Text(value)
                .foregroundColor(.primary)
        }
        .font(.subheadline)
    }
}
