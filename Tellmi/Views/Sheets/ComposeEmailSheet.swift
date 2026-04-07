//
//  ComposeEmailSheet.swift
//  Tellmi
//
//  Compose new email or reply
//

import SwiftUI

struct ComposeEmailSheet: View {
    let replyTo: MicrosoftMessageDetail?
    let replyAll: Bool
    let forward: Bool
    let accountIdentifier: String?
    
    @Environment(\.dismiss) var dismiss
    
    @State private var to: String = ""
    @State private var cc: String = ""
    @State private var subject: String = ""
    @State private var messageBody: String = ""
    @State private var attachments: [OneDriveItem] = []
    @State private var isSending = false
    @State private var error: String?
    @State private var showSuccess = false
    @State private var showingFilePicker = false
    
    private let graphService = MicrosoftGraphService.shared
    
    init(replyTo: MicrosoftMessageDetail? = nil, replyAll: Bool = false, forward: Bool = false, accountIdentifier: String? = nil) {
        self.replyTo = replyTo
        self.replyAll = replyAll
        self.forward = forward
        self.accountIdentifier = accountIdentifier
        
        // Pre-fill based on action
        if let original = replyTo {
            let originalSubject = original.subject ?? ""
            
            // Build quoted body
            let senderName = original.from?.emailAddress.name ?? original.from?.emailAddress.address ?? "Unknown"
            let dateStr = original.receivedDateTime?.formatted(date: .abbreviated, time: .shortened) ?? ""
            
            var quotedBody = "\n\n"
            quotedBody += "On \(dateStr), \(senderName) wrote:\n"
            
            // Get original body content
            if let body = original.body, let content = body.content {
                let cleanContent = Self.stripHTML(content)
                // Add > prefix to each line
                let quotedLines = cleanContent.split(separator: "\n").map { "> \($0)" }.joined(separator: "\n")
                quotedBody += quotedLines
            }
            
            if forward {
                _subject = State(initialValue: "Fwd: \(originalSubject)")
                _to = State(initialValue: "")
                _messageBody = State(initialValue: quotedBody)
            } else if replyAll {
                _to = State(initialValue: original.from?.emailAddress.address ?? "")
                // Add all CC recipients except current user
                let allRecipients = (original.toRecipients ?? [])
                    .map { $0.emailAddress.address ?? "" }
                    .filter { !$0.isEmpty }
                    .joined(separator: ", ")
                _cc = State(initialValue: allRecipients)
                _subject = State(initialValue: "Re: \(originalSubject)")
                _messageBody = State(initialValue: quotedBody)
            } else {
                // Regular reply
                _to = State(initialValue: original.from?.emailAddress.address ?? "")
                _subject = State(initialValue: "Re: \(originalSubject)")
                _messageBody = State(initialValue: quotedBody)
            }
        }
    }
    
    private static func stripHTML(_ html: String) -> String {
        return html
            .replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
            .replacingOccurrences(of: "&nbsp;", with: " ")
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
    
    var body: some View {
        NavigationView {
            Form {
                Section("Recipients") {
                    TextField("To", text: $to)
                        .textContentType(.emailAddress)
                        .keyboardType(.emailAddress)
                        .autocapitalization(.none)
                    
                    TextField("CC (optional)", text: $cc)
                        .textContentType(.emailAddress)
                        .keyboardType(.emailAddress)
                        .autocapitalization(.none)
                }
                
                Section("Message") {
                    TextField("Subject", text: $subject)
                    
                    TextEditor(text: $messageBody)
                        .frame(minHeight: 200)
                }
                
                Section {
                    if attachments.isEmpty {
                        Button(action: {
                            showingFilePicker = true
                        }) {
                            HStack {
                                Image(systemName: "paperclip")
                                Text("Add from OneDrive")
                            }
                        }
                    } else {
                        ForEach(attachments) { attachment in
                            HStack {
                                Image(systemName: "doc.fill")
                                    .foregroundColor(.secondary)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(attachment.name)
                                        .font(.body)
                                    if let size = attachment.size {
                                        Text(ByteCountFormatter.string(fromByteCount: Int64(size), countStyle: .file))
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                    }
                                }
                                Spacer()
                                Button(action: {
                                    attachments.removeAll { $0.id == attachment.id }
                                }) {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundColor(.secondary)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        
                        Button(action: {
                            showingFilePicker = true
                        }) {
                            HStack {
                                Image(systemName: "plus.circle.fill")
                                Text("Add More")
                            }
                        }
                    }
                } header: {
                    Text("Attachments (\(attachments.count))")
                }
                
                if let error = error {
                    Section {
                        Text(error)
                            .foregroundColor(.red)
                            .font(.caption)
                    }
                }
            }
            .navigationTitle(
                forward ? "Forward" : 
                replyAll ? "Reply All" : 
                replyTo == nil ? "New Email" : "Reply"
            )
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .primaryAction) {
                    if isSending {
                        ProgressView()
                    } else {
                        Button("Send") {
                            Task {
                                await sendEmail()
                            }
                        }
                        .disabled(!canSend)
                    }
                }
            }
        }
        .alert("Email Sent", isPresented: $showSuccess) {
            Button("OK") {
                dismiss()
            }
        } message: {
            Text("Your email has been sent successfully.")
        }
        .sheet(isPresented: $showingFilePicker) {
            OneDriveAttachmentPickerSheet(accountIdentifier: accountIdentifier) { selectedItems in
                // Add selected files to attachments (avoiding duplicates)
                for item in selectedItems {
                    if !attachments.contains(where: { $0.id == item.id }) {
                        attachments.append(item)
                    }
                }
            }
        }
    }
    
    private var canSend: Bool {
        !to.isEmpty && !subject.isEmpty && !messageBody.isEmpty
    }
    
    private func sendEmail() async {
        isSending = true
        error = nil
        
        do {
            guard !to.isEmpty else {
                error = "Please enter at least one recipient"
                isSending = false
                return
            }
            
            // Download and prepare attachments
            var mailAttachments: [MicrosoftMailAttachment] = []
            
            if !attachments.isEmpty {
                for item in attachments {
                    do {
                        let data = try await graphService.downloadOneDriveFile(itemId: item.id, accountId: nil)
                        let attachment = MicrosoftMailAttachment(
                            name: item.name,
                            contentType: item.file?.mimeType ?? "application/octet-stream",
                            contentBase64: data.base64EncodedString()
                        )
                        mailAttachments.append(attachment)
                    } catch {
                        print("⚠️ Failed to download attachment \(item.name): \(error)")
                        // Continue with other attachments
                    }
                }
            }
            
            // Send via Graph API with attachments
            try await graphService.sendMail(
                to: to,
                cc: cc,
                subject: subject,
                body: messageBody,
                attachments: mailAttachments
            )
            
            showSuccess = true
            
        } catch {
            self.error = "Failed to send: \(error.localizedDescription)"
            print("❌ Send email error: \(error)")
        }
        
        isSending = false
    }
    
    private func parseEmails(_ input: String) -> [String] {
        return input
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }
    

}
