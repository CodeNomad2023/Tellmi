//
//  EmailScreenView.swift
//  Tellmi
//
//  First real email screen scaffold (Week 2 Day 3).
//  Connected to Microsoft Graph when access token is present.
//

import SwiftUI

struct EmailScreenView: View {
    let navigationTitle: String
    let accountIdentifier: String?

    @State private var selectedFolderId: String?
    @State private var folders: [MicrosoftMailFolder] = []
    @State private var messages: [MicrosoftMessage] = []

    @State private var showComposeSheet = false
    @State private var searchText = ""
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var selectedMessage: MicrosoftMessage?

    @StateObject private var auth = MicrosoftAuthService.shared
    private let graph = MicrosoftGraphService.shared

    init(navigationTitle: String = "Email", accountIdentifier: String? = nil) {
        self.navigationTitle = navigationTitle
        self.accountIdentifier = accountIdentifier
    }

    private var selectedFolderName: String {
        folders.first(where: { $0.id == selectedFolderId })?.displayName ?? "Inbox"
    }

    private var filteredMessages: [MicrosoftMessage] {
        guard !searchText.isEmpty else { return messages }
        return messages.filter {
            let sender = $0.from?.emailAddress.name ?? $0.from?.emailAddress.address ?? ""
            let subject = $0.subject ?? ""
            let preview = $0.bodyPreview ?? ""
            return sender.localizedCaseInsensitiveContains(searchText)
                || subject.localizedCaseInsensitiveContains(searchText)
                || preview.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        VStack(spacing: 12) {
            if !graph.hasAccessToken(for: accountIdentifier) {
                connectState
            } else {
                folderPicker
                searchBar
                messageList
            }
        }
        .padding()
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                if graph.hasAccessToken(for: accountIdentifier) {
                    Button {
                        Task { await reload() }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                }

                Button {
                    showComposeSheet = true
                } label: {
                    Image(systemName: "square.and.pencil")
                }
            }
        }
        .sheet(isPresented: $showComposeSheet) {
            ComposeEmailScaffoldView(accountIdentifier: accountIdentifier)
        }
        .sheet(item: $selectedMessage, onDismiss: {
            Task { await reload() }
        }) { message in
            EmailMessageDetailView(message: message, accountIdentifier: accountIdentifier)
        }
        .task {
            await reload()
        }
    }

    private var connectState: some View {
        VStack(spacing: 12) {
            ContentUnavailableView {
                Label("Connect Microsoft", systemImage: "envelope.badge")
            } description: {
                Text("Sign in with Microsoft to load real folders and Inbox messages.")
            } actions: {
                Button(auth.isAuthenticating ? "Connecting..." : "Sign in with Microsoft") {
                    Task {
                        do {
                            let targetAccountId = accountIdentifier ?? UUID().uuidString
                            _ = try await auth.signIn(accountId: targetAccountId, displayName: navigationTitle, createIfMissing: true)
                            errorMessage = nil
                            await reload()
                        } catch {
                            print("❌ Microsoft sign-in failed: \(error.localizedDescription)")
                            errorMessage = error.localizedDescription
                        }
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(auth.isAuthenticating)
            }

            if let errorMessage {
                Text(errorMessage)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var folderPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(folders) { folder in
                    let isSelected = selectedFolderId == folder.id
                    Button {
                        selectedFolderId = folder.id
                        Task { await loadMessages() }
                    } label: {
                        HStack(spacing: 6) {
                            Text(folder.displayName)
                                .font(.caption)
                                .fontWeight(isSelected ? .semibold : .regular)
                            if let unread = folder.unreadItemCount, unread > 0 {
                                Text("\(unread)")
                                    .font(.caption2)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color.blue)
                                    .foregroundStyle(.white)
                                    .clipShape(Capsule())
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(isSelected ? Color.blue.opacity(0.18) : Color(.systemGray6))
                        .foregroundColor(isSelected ? .blue : .primary)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField("Search \(selectedFolderName)", text: $searchText)
                .textFieldStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private var messageList: some View {
        Group {
            if isLoading {
                VStack(spacing: 8) {
                    ProgressView()
                    Text("Loading email…")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let errorMessage {
                ContentUnavailableView(
                    "Email Error",
                    systemImage: "exclamationmark.triangle",
                    description: Text(errorMessage)
                )
            } else if filteredMessages.isEmpty {
                ContentUnavailableView(
                    "No Messages",
                    systemImage: "tray",
                    description: Text("No messages found in \(selectedFolderName).")
                )
            } else {
                List(filteredMessages) { message in
                    Button {
                        selectedMessage = message
                    } label: {
                        EmailMessageRow(message: message)
                    }
                    .buttonStyle(.plain)
                    .listRowInsets(EdgeInsets(top: 8, leading: 0, bottom: 8, trailing: 0))
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                }
                .listStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Data Loading

    private func reload() async {
        guard graph.hasAccessToken else { return }

        await MainActor.run {
            isLoading = true
            errorMessage = nil
        }

        do {
            let fetchedFolders = try await graph.fetchMailFolders(accountId: accountIdentifier)
            await MainActor.run {
                // prioritize core folders first when present
                folders = sortFolders(fetchedFolders)
                if selectedFolderId == nil || !folders.contains(where: { $0.id == selectedFolderId }) {
                    selectedFolderId = folders.first?.id
                }
            }
            await loadMessages()
        } catch {
            await MainActor.run {
                isLoading = false
                errorMessage = error.localizedDescription
            }
        }
    }

    private func loadMessages() async {
        guard let folderId = selectedFolderId else {
            await MainActor.run { isLoading = false }
            return
        }

        do {
            let fetched = try await graph.fetchMessages(folderId: folderId, top: 40, accountId: accountIdentifier)
            await MainActor.run {
                messages = fetched
                isLoading = false
                errorMessage = nil
            }
            
            // Sync to platform
            await PlatformBridgeService.shared.syncEmailData(messages: fetched, folderId: folderId)
            
        } catch {
            await MainActor.run {
                isLoading = false
                errorMessage = error.localizedDescription
            }
        }
    }
    


    private func sortFolders(_ list: [MicrosoftMailFolder]) -> [MicrosoftMailFolder] {
        let priorityNames = ["inbox", "sent items", "sent", "drafts", "deleted items", "deleted"]
        return list.sorted { a, b in
            let aIndex = priorityNames.firstIndex(of: a.displayName.lowercased()) ?? Int.max
            let bIndex = priorityNames.firstIndex(of: b.displayName.lowercased()) ?? Int.max
            if aIndex != bIndex { return aIndex < bIndex }
            return a.displayName < b.displayName
        }
    }
}

private struct EmailMessageRow: View {
    let message: MicrosoftMessage

    private var sender: String {
        message.from?.emailAddress.name ?? message.from?.emailAddress.address ?? "Unknown"
    }

    private var subject: String {
        let value = message.subject?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return value.isEmpty ? "(No Subject)" : value
    }

    private var preview: String {
        let value = message.bodyPreview?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return value.isEmpty ? "No preview" : value
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Circle()
                .fill((message.isRead ?? true) ? Color(.systemGray5) : Color.blue.opacity(0.18))
                .frame(width: 36, height: 36)
                .overlay(
                    Text(String(sender.prefix(1)).uppercased())
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundColor((message.isRead ?? true) ? .secondary : .blue)
                )

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(sender)
                        .font(.subheadline)
                        .fontWeight((message.isRead ?? true) ? .regular : .semibold)
                        .lineLimit(1)
                    Spacer()
                    if let timestamp = message.receivedDateTime {
                        Text(timestamp, style: .relative)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }

                Text(subject)
                    .font(.caption)
                    .fontWeight((message.isRead ?? true) ? .regular : .semibold)
                    .lineLimit(1)

                Text(preview)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .padding(10)
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

private struct EmailMessageDetailView: View {
    let message: MicrosoftMessage
    let accountIdentifier: String?
    @Environment(\.dismiss) private var dismiss

    @State private var detail: MicrosoftMessageDetail?
    @State private var isLoading = false
    @State private var actionError: String?
    @State private var showReplySheet = false

    private let graph = MicrosoftGraphService.shared

    private var sender: String {
        let source = detail?.from?.emailAddress ?? message.from?.emailAddress
        return source?.name ?? source?.address ?? "Unknown"
    }

    private var subject: String {
        let value = (detail?.subject ?? message.subject ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? "(No Subject)" : value
    }

    private var bodyText: String {
        let htmlOrText = detail?.body?.content?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let htmlOrText, !htmlOrText.isEmpty {
            return htmlOrText.htmlToReadableText
        }
        let preview = message.bodyPreview?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return preview.isEmpty ? "No preview available." : preview
    }

    private var isRead: Bool {
        detail?.isRead ?? message.isRead ?? true
    }

    private var webLink: String? {
        detail?.webLink ?? message.webLink
    }

    private var replySubject: String {
        let base = subject.trimmingCharacters(in: .whitespacesAndNewlines)
        if base.lowercased().hasPrefix("re:") { return base }
        return "Re: \(base)"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text(subject)
                        .font(.title3)
                        .fontWeight(.semibold)

                    HStack {
                        Label(sender, systemImage: "person.fill")
                        Spacer()
                        if let date = detail?.receivedDateTime ?? message.receivedDateTime {
                            Text(date, style: .date)
                                .foregroundStyle(.secondary)
                                .font(.caption)
                        }
                    }
                    .font(.subheadline)

                    Divider()

                    if isLoading {
                        ProgressView("Loading message…")
                            .frame(maxWidth: .infinity, alignment: .leading)
                    } else {
                        Text(bodyText)
                            .font(.body)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    if let webLink, let url = URL(string: webLink) {
                        Link(destination: url) {
                            Label("Open full message in Outlook", systemImage: "arrow.up.right.square")
                        }
                        .padding(.top, 8)
                    }

                    if let actionError {
                        Text(actionError)
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                }
                .padding()
            }
            .navigationTitle("Message")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        Button("Reply") {
                            showReplySheet = true
                        }

                        Button(isRead ? "Mark as unread" : "Mark as read") {
                            Task { await toggleRead() }
                        }

                        Button("Delete", role: .destructive) {
                            Task { await deleteMessage() }
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
            .sheet(isPresented: $showReplySheet) {
                ComposeEmailScaffoldView(
                    accountIdentifier: accountIdentifier,
                    initialTo: detail?.from?.emailAddress.address ?? message.from?.emailAddress.address ?? "",
                    initialSubject: replySubject,
                    initialBody: ""
                )
            }
            .task {
                await loadDetail()
            }
        }
    }

    private func loadDetail() async {
        isLoading = true
        defer { isLoading = false }
        do {
            detail = try await graph.fetchMessageDetail(messageId: message.id, accountId: accountIdentifier)
            actionError = nil
        } catch {
            actionError = error.localizedDescription
        }
    }

    private func toggleRead() async {
        do {
            try await graph.markMessageRead(messageId: message.id, isRead: !isRead, accountId: accountIdentifier)
            if var detail {
                detail = MicrosoftMessageDetail(
                    id: detail.id,
                    subject: detail.subject,
                    bodyPreview: detail.bodyPreview,
                    body: detail.body,
                    receivedDateTime: detail.receivedDateTime,
                    sentDateTime: detail.sentDateTime,
                    isRead: !isRead,
                    from: detail.from,
                    toRecipients: detail.toRecipients,
                    ccRecipients: detail.ccRecipients,
                    webLink: detail.webLink
                )
                self.detail = detail
            } else {
                await loadDetail()
            }
            actionError = nil
        } catch {
            actionError = error.localizedDescription
        }
    }

    private func deleteMessage() async {
        do {
            try await graph.deleteMessage(messageId: message.id, accountId: accountIdentifier)
            actionError = nil
            dismiss()
        } catch {
            actionError = error.localizedDescription
        }
    }
}

private struct ComposeEmailScaffoldView: View {
    let accountIdentifier: String?
    private enum RecipientField: Hashable {
        case to
        case cc
        case bcc
    }

    @Environment(\.dismiss) private var dismiss

    @State private var to: String
    @State private var cc: String
    @State private var bcc: String
    @State private var subject: String
    @State private var bodyText: String
    @State private var suggestions: [MicrosoftEmailAddress] = []
    @State private var selectedAttachments: [ComposeAttachment] = []
    @State private var showOneDrivePicker = false
    @State private var isSending = false
    @State private var sendError: String?

    @FocusState private var focusedRecipientField: RecipientField?

    private let graph = MicrosoftGraphService.shared

    init(accountIdentifier: String? = nil, initialTo: String = "", initialSubject: String = "", initialBody: String = "") {
        self.accountIdentifier = accountIdentifier
        _to = State(initialValue: initialTo)
        _cc = State(initialValue: "")
        _bcc = State(initialValue: "")
        _subject = State(initialValue: initialSubject)
        _bodyText = State(initialValue: initialBody)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("To") {
                    TextField("recipient@company.com", text: $to)
                        .textInputAutocapitalization(.never)
                        .keyboardType(.emailAddress)
                        .focused($focusedRecipientField, equals: .to)
                        .onChange(of: to) { _, _ in
                            if focusedRecipientField == .to {
                                Task { await loadSuggestions() }
                            }
                        }
                }

                Section("Cc / Bcc") {
                    TextField("cc@company.com", text: $cc)
                        .textInputAutocapitalization(.never)
                        .keyboardType(.emailAddress)
                        .focused($focusedRecipientField, equals: .cc)
                        .onChange(of: cc) { _, _ in
                            if focusedRecipientField == .cc {
                                Task { await loadSuggestions() }
                            }
                        }

                    TextField("bcc@company.com", text: $bcc)
                        .textInputAutocapitalization(.never)
                        .keyboardType(.emailAddress)
                        .focused($focusedRecipientField, equals: .bcc)
                        .onChange(of: bcc) { _, _ in
                            if focusedRecipientField == .bcc {
                                Task { await loadSuggestions() }
                            }
                        }

                    if !suggestions.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(suggestions, id: \.address) { suggestion in
                                Button {
                                    applySuggestion(suggestion)
                                } label: {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(suggestion.name ?? suggestion.address ?? "")
                                            .font(.caption)
                                            .foregroundStyle(.primary)
                                        if let address = suggestion.address {
                                            Text(address)
                                                .font(.caption2)
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.top, 4)
                    }
                }

                Section("Subject") {
                    TextField("Subject", text: $subject)
                }

                Section("Message") {
                    TextEditor(text: $bodyText)
                        .frame(minHeight: 180)
                }

                Section("Attachments") {
                    Button {
                        showOneDrivePicker = true
                    } label: {
                        Label("Attach from OneDrive", systemImage: "paperclip")
                    }

                    if selectedAttachments.isEmpty {
                        Text("No attachments")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(selectedAttachments) { attachment in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(attachment.name)
                                        .font(.caption)
                                    Text(attachment.readableSize)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Button(role: .destructive) {
                                    selectedAttachments.removeAll { $0.id == attachment.id }
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }

                if let sendError {
                    Section {
                        Text(sendError)
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle("Compose")
            .navigationBarTitleDisplayMode(.inline)
            .onChange(of: focusedRecipientField) { _, newField in
                if newField == nil {
                    suggestions = []
                } else {
                    Task { await loadSuggestions() }
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(isSending ? "Sending..." : "Send") {
                        Task { await sendMail() }
                    }
                    .disabled(isSending || to.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || subject.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .sheet(isPresented: $showOneDrivePicker) {
                OneDrivePickerView(accountIdentifier: accountIdentifier) { attachment in
                    if !selectedAttachments.contains(where: { $0.id == attachment.id }) {
                        selectedAttachments.append(attachment)
                    }
                }
            }
        }
    }

    private func applySuggestion(_ suggestion: MicrosoftEmailAddress) {
        guard let address = suggestion.address, !address.isEmpty else { return }

        switch focusedRecipientField {
        case .to:
            to = replacingLastRecipient(in: to, with: address)
        case .cc:
            cc = replacingLastRecipient(in: cc, with: address)
        case .bcc:
            bcc = replacingLastRecipient(in: bcc, with: address)
        case .none:
            to = replacingLastRecipient(in: to, with: address)
        }

        suggestions = []
    }

    private func replacingLastRecipient(in raw: String, with address: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.contains(",") {
            var parts = trimmed.split(separator: ",").map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
            if !parts.isEmpty {
                parts[parts.count - 1] = address
                return parts.joined(separator: ", ")
            }
        }
        return address
    }

    private func currentSuggestionQuery() -> String {
        let activeValue: String
        switch focusedRecipientField {
        case .to, .none:
            activeValue = to
        case .cc:
            activeValue = cc
        case .bcc:
            activeValue = bcc
        }

        let parts = activeValue.split(separator: ",").map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
        return parts.last ?? activeValue.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func loadSuggestions() async {
        let query = currentSuggestionQuery()
        guard query.count >= 2 else {
            suggestions = []
            return
        }

        do {
            suggestions = try await graph.fetchRecipientSuggestions(query: query, accountId: accountIdentifier)
        } catch {
            suggestions = []
        }
    }

    private func sendMail() async {
        isSending = true
        defer { isSending = false }

        do {
            let attachments = selectedAttachments.map {
                MicrosoftMailAttachment(name: $0.name, contentType: $0.contentType, contentBase64: $0.contentBase64)
            }
            try await graph.sendMail(
                to: to,
                cc: cc,
                bcc: bcc,
                subject: subject,
                body: bodyText,
                attachments: attachments,
                accountId: accountIdentifier
            )
            sendError = nil
            dismiss()
        } catch {
            sendError = error.localizedDescription
        }
    }
}

private struct ComposeAttachment: Identifiable {
    let id: String
    let name: String
    let contentType: String
    let contentBase64: String
    let sizeBytes: Int

    var readableSize: String {
        ByteCountFormatter.string(fromByteCount: Int64(sizeBytes), countStyle: .file)
    }
}

private struct OneDrivePickerView: View {
    let accountIdentifier: String?
    @Environment(\.dismiss) private var dismiss

    @State private var items: [OneDriveItem] = []
    @State private var query = ""
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var folderStack: [OneDriveItem] = []
    @State private var selectedFiles: [String: OneDriveItem] = [:]

    let onPick: (ComposeAttachment) -> Void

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
                    Button("Close") { dismiss() }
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
                            Task { await attachSelectedFiles() }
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
                }
            }
        }
    }

    private func loadItems() async {
        isLoading = true
        defer { isLoading = false }
        do {
            if isSearching {
                items = try await graph.fetchOneDriveItems(query: query, accountId: accountIdentifier)
            } else {
                items = try await graph.fetchOneDriveChildren(parentItemId: currentFolderId, accountId: accountIdentifier)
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

    private func attachSelectedFiles() async {
        let selectedItems = Array(selectedFiles.values).filter { $0.isFile }
        guard !selectedItems.isEmpty else { return }

        isLoading = true
        defer { isLoading = false }

        do {
            for item in selectedItems {
                let data = try await graph.downloadOneDriveFile(itemId: item.id, accountId: accountIdentifier)
                let attachment = ComposeAttachment(
                    id: item.id,
                    name: item.name,
                    contentType: item.file?.mimeType ?? "application/octet-stream",
                    contentBase64: data.base64EncodedString(),
                    sizeBytes: data.count
                )
                onPick(attachment)
            }

            selectedFiles.removeAll()
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

private extension String {
    var htmlToReadableText: String {
        guard let data = data(using: .utf8) else { return self }
        if let attributed = try? NSAttributedString(
            data: data,
            options: [
                .documentType: NSAttributedString.DocumentType.html,
                .characterEncoding: String.Encoding.utf8.rawValue
            ],
            documentAttributes: nil
        ) {
            return attributed.string.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return self
    }
}

#Preview {
    NavigationStack {
        EmailScreenView()
            .navigationTitle("Email")
    }
}
