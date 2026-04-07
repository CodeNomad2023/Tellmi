//
//  OneDriveAttachmentPickerSheet.swift
//  Tellmi
//
//  Simplified OneDrive picker for email attachments
//

import SwiftUI

struct OneDriveAttachmentPickerSheet: View {
    let accountIdentifier: String?
    let onSelect: ([OneDriveItem]) -> Void
    
    @Environment(\.dismiss) private var dismiss
    
    @State private var items: [OneDriveItem] = []
    @State private var query = ""
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var folderStack: [OneDriveItem] = []
    @State private var selectedFiles: [String: OneDriveItem] = [:]
    
    private let graph = MicrosoftGraphService.shared
    
    private var sortedItems: [OneDriveItem] {
        items.sorted { a, b in
            if a.isFolder != b.isFolder { return a.isFolder && !b.isFolder }
            return a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending
        }
    }
    
    private var currentFolderId: String? {
        folderStack.last?.id
    }
    
    private var titleText: String {
        folderStack.last?.name ?? "OneDrive"
    }
    
    private var isSearching: Bool {
        !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    
    var body: some View {
        NavigationStack {
            List(sortedItems) { item in
                Button {
                    Task { await handleTap(item) }
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: item.isFolder ? "folder.fill" : "doc.fill")
                            .foregroundStyle(item.isFolder ? .blue : .secondary)
                        
                        VStack(alignment: .leading, spacing: 4) {
                            Text(item.name)
                                .font(.body)
                                .foregroundStyle(.primary)
                            
                            HStack {
                                if item.isFolder {
                                    Text("Folder")
                                    if let count = item.folder?.childCount {
                                        Text("• \(count) items")
                                    }
                                } else {
                                    Text(item.file?.mimeType ?? "file")
                                    if let size = item.size {
                                        Text("• \(ByteCountFormatter.string(fromByteCount: Int64(size), countStyle: .file))")
                                    }
                                }
                            }
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        }
                        
                        Spacer()
                        
                        if item.isFolder {
                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        } else {
                            Image(systemName: selectedFiles[item.id] != nil ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(selectedFiles[item.id] != nil ? Color.blue : Color.secondary)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
            .overlay {
                if isLoading { ProgressView("Loading OneDrive…") }
            }
            .searchable(text: $query, prompt: "Search OneDrive files/folders")
            .onSubmit(of: .search) {
                Task { await loadItems() }
            }
            .onChange(of: query) { _, newValue in
                if newValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Task { await loadItems() }
                }
            }
            .navigationTitle(titleText)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                
                ToolbarItem(placement: .topBarLeading) {
                    if !folderStack.isEmpty && !isSearching {
                        Button {
                            folderStack.removeLast()
                            Task { await loadItems() }
                        } label: {
                            Label("Back", systemImage: "chevron.left")
                        }
                    }
                }
                
                ToolbarItemGroup(placement: .topBarTrailing) {
                    if !selectedFiles.isEmpty {
                        Button("Add (\(selectedFiles.count))") {
                            let selected = Array(selectedFiles.values)
                            selectedFiles.removeAll()
                            onSelect(selected)
                            dismiss()
                        }
                        .fontWeight(.semibold)
                    }
                    
                    Button {
                        Task { await loadItems() }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                }
            }
            .task { await loadItems() }
            .safeAreaInset(edge: .bottom) {
                if let errorMessage {
                    Text(errorMessage)
                        .font(.caption)
                        .foregroundStyle(.red)
                        .padding(8)
                        .background(Color(.systemBackground))
                }
            }
        }
    }
    
    private func loadItems() async {
        isLoading = true
        defer { isLoading = false }
        do {
            if isSearching {
                items = try await graph.fetchOneDriveItems(query: query, accountId: nil)
            } else {
                items = try await graph.fetchOneDriveChildren(parentItemId: currentFolderId, accountId: nil)
            }
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }
    
    private func handleTap(_ item: OneDriveItem) async {
        if item.isFolder {
            folderStack.append(item)
            await loadItems()
            return
        }
        
        if selectedFiles[item.id] != nil {
            selectedFiles.removeValue(forKey: item.id)
        } else {
            selectedFiles[item.id] = item
        }
    }
}

#Preview {
    OneDriveAttachmentPickerSheet(accountIdentifier: nil) { items in
        print("Selected \(items.count) files")
    }
}
