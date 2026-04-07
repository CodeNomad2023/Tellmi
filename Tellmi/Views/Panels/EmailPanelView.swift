//
//  EmailPanelView.swift
//  Tellmi
//
//  Email panel using generic picker + dataList elements
//

import SwiftUI

struct EmailPanelView: View {
    let panel: AppletPanel
    
    @ObservedObject var authService = MicrosoftAuthService.shared
    @ObservedObject var dataSource = DataSourceManager.shared
    @ObservedObject var registry = PanelRegistry.shared
    
    @State private var folders: [PickerOption] = []
    @State private var selectedFolderId: String = "inbox"
    @State private var messages: [Any] = []
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var hasMore = false
    @State private var currentPage = 0
    @State private var showingComposeSheet = false
    @State private var selectedMessageId: String?
    @State private var showingDetail = false
    
    private var currentPanel: AppletPanel {
        registry.panels[panel.id] ?? panel
    }
    
    private var displayTitle: String {
        let accountName = currentPanel.config.accountName
        let accountId = currentPanel.config.accountId
        print("📧 EmailPanelView displayTitle: accountId=\(accountId ?? "nil"), accountName=\(accountName ?? "nil")")
        
        if let accountName = accountName, !accountName.isEmpty {
            return "\(accountName) Email"
        }
        return currentPanel.config.title
    }
    
    var body: some View {
        VStack(spacing: 12) {
            // Header with title and compose button
            HStack {
                Text(displayTitle)
                    .font(.system(size: 20, weight: .bold))
                
                Spacer()
                
                if authService.isAuthenticated {
                    Button(action: {
                        showingComposeSheet = true
                    }) {
                        Image(systemName: "square.and.pencil")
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
            
            // Auth check
            if !authService.isAuthenticated {
                VStack(spacing: 16) {
                    Image(systemName: "envelope.badge")
                        .font(.system(size: 48))
                        .foregroundColor(.blue.opacity(0.5))
                    
                    Text("Connect Microsoft Account")
                        .font(.headline)
                    
                    Text("Access your email, calendar, and files")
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
                            await loadFolders()
                            await loadMessages()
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
                // Folder picker
                if !folders.isEmpty {
                    PickerElement(
                        options: folders,
                        selectedId: $selectedFolderId
                    )
                    .padding(.horizontal)
                    .onChange(of: selectedFolderId) { _, newValue in
                        Task {
                            await loadMessages()
                        }
                    }
                }
                
                // Email list or error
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
                } else {
                    // Data list with email template
                    ScrollView {
                        VStack(spacing: 8) {
                            ForEach(messages.indices, id: \.self) { index in
                                if let messageDict = messages[index] as? [String: Any],
                                   let messageId = messageDict["id"] as? String {
                                    DataListRow(
                                        item: messages[index],
                                        template: emailTemplate
                                    )
                                    .padding(.horizontal, 4)
                                    .onTapGesture {
                                        selectedMessageId = messageId
                                        showingDetail = true
                                    }
                                }
                            }
                            
                            if hasMore && !isLoading {
                                Button(action: {
                                    Task {
                                        await loadMoreMessages()
                                    }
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
                    .frame(maxHeight: 400)
                }
            }
        }
        .task {
            if authService.isAuthenticated {
                await loadFolders()
                await loadMessages()
            }
        }
        .sheet(isPresented: $showingComposeSheet) {
            ComposeEmailSheet(accountIdentifier: panel.config.accountId)
        }
        .sheet(isPresented: $showingDetail) {
            if let messageId = selectedMessageId {
                EmailDetailSheet(messageId: messageId, accountIdentifier: panel.config.accountId)
            }
        }
    }
    
    // MARK: - Email Template
    
    private var emailTemplate: RowTemplate {
        RowTemplate(from: [
            "avatar": AnyCodable("{{from.initials}}"),
            "title": AnyCodable("{{from.name}}"),
            "subtitle": AnyCodable("{{subject}}"),
            "detail": AnyCodable("{{bodyPreview|truncate}}"),
            "meta": AnyCodable("{{receivedDateTime|relative}}")
        ])
    }
    
    // MARK: - Data Loading
    
    private func loadFolders() async {
        do {
            let graphService = MicrosoftGraphService.shared
            let msftFolders = try await graphService.fetchMailFolders(accountId: panel.config.accountId)
            
            // Filter common folders
            let commonFolders = ["inbox", "sentitems", "drafts", "deleteditems"]
            folders = msftFolders.compactMap { folder in
                let normalized = folder.displayName.lowercased().replacingOccurrences(of: " ", with: "")
                guard commonFolders.contains(normalized) else { return nil }
                
                return PickerOption(
                    id: folder.id,
                    label: folder.displayName,
                    badge: folder.unreadItemCount
                )
            }
            
            // Sort: Inbox first
            folders.sort { a, b in
                if a.label.lowercased().contains("inbox") { return true }
                if b.label.lowercased().contains("inbox") { return false }
                return a.label < b.label
            }
            
            // Select inbox by default
            if let inbox = folders.first {
                selectedFolderId = inbox.id
            }
            
            print("✅ Loaded \(folders.count) folders")
            
        } catch {
            print("❌ Failed to load folders: \(error)")
            errorMessage = "Could not load folders"
        }
    }
    
    private func loadMessages() async {
        isLoading = true
        errorMessage = nil
        currentPage = 0
        
        do {
            let items = try await dataSource.fetch(
                source: "microsoft-graph",
                endpoint: "/me/mailFolders/{folderId}/messages",
                params: [
                    "folderId": selectedFolderId,
                    "top": 50,
                    "skip": 0
                ]
            )
            
            messages = items
            hasMore = items.count >= 50
            
            print("✅ Loaded \(messages.count) messages")
            
        } catch {
            print("❌ Failed to load messages: \(error)")
            errorMessage = error.localizedDescription
        }
        
        isLoading = false
    }
    
    private func loadMoreMessages() async {
        guard !isLoading else { return }
        
        isLoading = true
        currentPage += 1
        
        do {
            let items = try await dataSource.fetch(
                source: "microsoft-graph",
                endpoint: "/me/mailFolders/{folderId}/messages",
                params: [
                    "folderId": selectedFolderId,
                    "top": 50,
                    "skip": currentPage * 50
                ]
            )
            
            messages.append(contentsOf: items)
            hasMore = items.count >= 50
            
            print("✅ Loaded \(items.count) more messages (page \(currentPage))")
            
        } catch {
            print("❌ Failed to load more: \(error)")
        }
        
        isLoading = false
    }
}
