//
//  OneDrivePanelView.swift
//  Tellmi
//
//  OneDrive folder browser using DataListRow + template (config-driven)
//

import SwiftUI

struct OneDrivePanelView: View {
    let panel: AppletPanel
    
    @ObservedObject var authService = MicrosoftAuthService.shared
    @ObservedObject var dataSource = DataSourceManager.shared
    @ObservedObject var registry = PanelRegistry.shared
    
    @State private var items: [Any] = []
    @State private var folderStack: [(id: String?, name: String)] = [(id: nil, name: "OneDrive")]
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var searchQuery = ""
    @State private var previewFileURL: URL?
    @State private var showingPreview = false
    
    private var currentFolderId: String? {
        folderStack.last?.id
    }
    
    private var currentFolderName: String {
        folderStack.last?.name ?? "OneDrive"
    }
    
    private var isSearching: Bool {
        !searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    
    private var currentPanel: AppletPanel {
        registry.panels[panel.id] ?? panel
    }
    
    private var displayTitle: String {
        if let accountName = currentPanel.config.accountName, !accountName.isEmpty {
            return "\(accountName) OneDrive"
        }
        return currentPanel.config.title
    }
    
    var body: some View {
        let _ = print("📁 OneDrive body: isAuthenticated=\(authService.isAuthenticated), accounts=\(authService.accounts.count)")
        
        VStack(spacing: 12) {
            // Header with breadcrumb navigation
            HStack {
                // Back button
                if folderStack.count > 1 && !isSearching {
                    Button(action: {
                        _ = folderStack.popLast()
                        Task { await loadItems() }
                    }) {
                        HStack(spacing: 4) {
                            Image(systemName: "chevron.left")
                                .font(.caption)
                            Text("Back")
                                .font(.subheadline)
                        }
                        .foregroundColor(.blue)
                    }
                }
                
                // Current folder name (or account name at root)
                Text(currentFolderId == nil ? displayTitle : currentFolderName)
                    .font(.system(size: 20, weight: .bold))
                    .lineLimit(1)
                
                Spacer()
                
                // Refresh button
                if authService.isAuthenticated {
                    Button(action: {
                        Task { await loadItems() }
                    }) {
                        Image(systemName: "arrow.clockwise")
                            .foregroundColor(.blue)
                            .font(.title3)
                    }
                }
                
                if isLoading {
                    ProgressView()
                        .scaleEffect(0.8)
                }
            }
            .padding(.horizontal)
            
            // Search bar
            if authService.isAuthenticated {
                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(.secondary)
                    
                    TextField("Search OneDrive", text: $searchQuery)
                        .textFieldStyle(.plain)
                        .onSubmit {
                            Task { await loadItems() }
                        }
                    
                    if !searchQuery.isEmpty {
                        Button(action: {
                            searchQuery = ""
                            Task { await loadItems() }
                        }) {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(.secondary)
                        }
                    }
                }
                .padding(8)
                .background(Color(.systemGray6))
                .cornerRadius(8)
                .padding(.horizontal)
            }
            
            // Auth check
            if !authService.isAuthenticated {
                VStack(spacing: 16) {
                    Image(systemName: "folder.badge.plus")
                        .font(.system(size: 48))
                        .foregroundColor(.blue.opacity(0.5))
                    
                    Text("Connect Microsoft Account")
                        .font(.headline)
                    
                    Text("Access your OneDrive files and folders")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                    
                    Button(action: {
                        Task {
                            if let account = try? await authService.signInNewAccount(displayName: "Microsoft Account") {
                                // Bind this panel to the new account
                                var updatedConfig = currentPanel.config
                                updatedConfig.accountId = account.id
                                updatedConfig.accountName = account.displayName
                                registry.update(panelId: panel.id, config: updatedConfig)
                            }
                            await loadItems()
                        }
                    }) {
                        HStack {
                            Image(systemName: "person.crop.circle.badge.checkmark")
                            Text("Sign In")
                        }
                        .padding(.horizontal, 24)
                        .padding(.vertical, 12)
                        .background(Color.blue)
                        .foregroundColor(.white)
                        .cornerRadius(8)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 40)
                
            } else {
                // Items list using DataListRow (config-driven!)
                if let error = errorMessage {
                    VStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle")
                            .font(.largeTitle)
                            .foregroundColor(.orange)
                        Text(error)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 40)
                } else if items.isEmpty && !isLoading {
                    VStack(spacing: 16) {
                        Image(systemName: "folder")
                            .font(.system(size: 48))
                            .foregroundColor(.secondary.opacity(0.5))
                        
                        Text(isSearching ? "No results found" : "Folder is empty")
                            .font(.headline)
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 40)
                } else {
                    ScrollView {
                        VStack(spacing: 8) {
                            ForEach(items.indices, id: \.self) { index in
                                if let itemDict = items[index] as? [String: Any],
                                   let itemId = itemDict["id"] as? String,
                                   let isFolder = itemDict["isFolder"] as? Bool {
                                    DataListRow(
                                        item: items[index],
                                        template: oneDriveTemplate
                                    )
                                    .padding(.horizontal, 4)
                                    .onTapGesture {
                                        Task {
                                            await handleItemTap(itemId: itemId, isFolder: isFolder)
                                        }
                                    }
                                }
                            }
                        }
                    }
                    .frame(maxHeight: 400)
                }
            }
        }
        .task {
            if authService.isAuthenticated {
                await loadItems()
            }
        }
        .sheet(isPresented: $showingPreview) {
            if let url = previewFileURL {
                QuickLookPreview(url: url)
            }
        }
    }
    
    // MARK: - OneDrive Template (Config-Driven!)
    
    private var oneDriveTemplate: RowTemplate {
        RowTemplate(from: [
            "icon": AnyCodable("{{icon}}"),
            "iconColor": AnyCodable("{{iconColor}}"),
            "title": AnyCodable("{{name}}"),
            "subtitle": AnyCodable("{{subtitle}}"),
            "detail": AnyCodable("{{size|fileSize}}"),
            "action": AnyCodable("{{action}}")
        ])
    }
    
    // MARK: - Data Loading
    
    private func loadItems() async {
        isLoading = true
        defer { isLoading = false }
        
        do {
            print("📁 OneDrive: Loading items")
            print("📁 OneDrive: isAuthenticated: \(authService.isAuthenticated)")
            print("📁 OneDrive: accounts count: \(authService.accounts.count)")
            
            let graphService = MicrosoftGraphService.shared
            
            let driveItems: [OneDriveItem]
            if isSearching {
                driveItems = try await graphService.fetchOneDriveItems(query: searchQuery, accountId: panel.config.accountId)
            } else {
                driveItems = try await graphService.fetchOneDriveChildren(parentItemId: currentFolderId, accountId: panel.config.accountId)
            }
            
            // Convert to dictionaries for DataListRow
            items = driveItems.map { item -> [String: Any] in
                // Compute display values
                let icon = item.isFolder ? "folder.fill" : "doc.fill"
                let iconColor = item.isFolder ? "#007AFF" : "#8E8E93"
                let action = item.isFolder ? "chevron.right" : ""
                
                var subtitle = ""
                if item.isFolder {
                    if let count = item.folder?.childCount {
                        subtitle = "Folder • \(count) items"
                    } else {
                        subtitle = "Folder"
                    }
                } else {
                    if let mimeType = item.file?.mimeType {
                        subtitle = mimeType.split(separator: "/").last.map(String.init) ?? "file"
                    } else {
                        subtitle = "file"
                    }
                }
                
                var dict: [String: Any] = [
                    "id": item.id,
                    "name": item.name,
                    "isFolder": item.isFolder,
                    "isFile": item.isFile,
                    "icon": icon,
                    "iconColor": iconColor,
                    "subtitle": subtitle,
                    "action": action
                ]
                
                if let size = item.size {
                    dict["size"] = size
                }
                
                if let folder = item.folder {
                    dict["folder"] = [
                        "childCount": folder.childCount ?? 0
                    ]
                }
                
                if let file = item.file {
                    dict["file"] = [
                        "mimeType": file.mimeType ?? "file"
                    ]
                }
                
                return dict
            }
            
            errorMessage = nil
        } catch {
            print("❌ OneDrive load error: \(error)")
            errorMessage = error.localizedDescription
            items = []
        }
    }
    
    private func handleItemTap(itemId: String, isFolder: Bool) async {
        if isFolder {
            // Find the item to get its name
            if let itemDict = items.first(where: { ($0 as? [String: Any])?["id"] as? String == itemId }) as? [String: Any],
               let name = itemDict["name"] as? String {
                folderStack.append((id: itemId, name: name))
                await loadItems()
            }
        } else {
            // File tapped - download and preview
            print("📄 File tapped: \(itemId)")
            await downloadAndPreviewFile(itemId: itemId)
        }
    }
    
    private func downloadAndPreviewFile(itemId: String) async {
        isLoading = true
        defer { isLoading = false }
        
        do {
            let graphService = MicrosoftGraphService.shared
            let data = try await graphService.downloadOneDriveFile(itemId: itemId, accountId: nil)
            
            // Find file name
            if let itemDict = items.first(where: { ($0 as? [String: Any])?["id"] as? String == itemId }) as? [String: Any],
               let name = itemDict["name"] as? String {
                
                // Save to temp directory
                let tempDir = FileManager.default.temporaryDirectory
                let fileURL = tempDir.appendingPathComponent(name)
                
                try data.write(to: fileURL)
                
                print("✅ Downloaded file to: \(fileURL.path)")
                
                // Show preview
                previewFileURL = fileURL
                showingPreview = true
            }
        } catch {
            print("❌ Failed to download file: \(error)")
            errorMessage = "Failed to open file: \(error.localizedDescription)"
        }
    }
}

#Preview {
    OneDrivePanelView(panel: AppletPanel(
        config: AppletPanelConfig(
            type: .onedrive,
            title: "OneDrive",
            displayConfig: DisplayConfig(layout: .list),
            dataBinding: DataBinding(
                source: .manual,
                namespace: "onedrive.files"
            )
        )
    ))
}
