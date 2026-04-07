//
//  EmailDetailSheet.swift
//  Tellmi
//
//  Email detail view with reply option
//

import SwiftUI

struct EmailDetailSheet: View {
    let messageId: String
    let accountIdentifier: String?
    
    @Environment(\.dismiss) var dismiss
    
    @State private var message: MicrosoftMessageDetail?
    @State private var isLoading = true
    @State private var error: String?
    @State private var showingReply = false
    @State private var showingReplyAll = false
    @State private var showingForward = false
    
    private let graphService = MicrosoftGraphService.shared
    
    var body: some View {
        NavigationView {
            Group {
                if isLoading {
                    ProgressView("Loading email...")
                } else if let error = error {
                    VStack(spacing: 16) {
                        Image(systemName: "exclamationmark.triangle")
                            .font(.largeTitle)
                            .foregroundColor(.orange)
                        Text(error)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                } else if let message = message {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 16) {
                            // Subject
                            Text(message.subject ?? "(No Subject)")
                                .font(.title2)
                                .fontWeight(.bold)
                            
                            // From
                            if let from = message.from {
                                HStack(spacing: 8) {
                                    Circle()
                                        .fill(Color.blue.opacity(0.2))
                                        .frame(width: 40, height: 40)
                                        .overlay(
                                            Text(extractInitials(from: from.emailAddress.name ?? from.emailAddress.address ?? ""))
                                                .font(.subheadline)
                                                .fontWeight(.semibold)
                                                .foregroundColor(.blue)
                                        )
                                    
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(from.emailAddress.name ?? from.emailAddress.address ?? "Unknown")
                                            .font(.subheadline)
                                            .fontWeight(.semibold)
                                        Text(from.emailAddress.address ?? "")
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                    }
                                    
                                    Spacer()
                                    
                                    if let receivedDate = message.receivedDateTime {
                                        Text(receivedDate, format: .dateTime)
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                    }
                                }
                            }
                            
                            Divider()
                            
                            // Body
                            if let body = message.body, let bodyContent = body.content {
                                if body.contentType == "html" {
                                    // Strip HTML tags for now (could use WKWebView for rich display)
                                    Text(stripHTML(bodyContent))
                                        .font(.body)
                                } else {
                                    Text(bodyContent)
                                        .font(.body)
                                }
                            }
                            
                            // Actions
                            VStack(spacing: 12) {
                                HStack(spacing: 12) {
                                    Button(action: {
                                        showingReply = true
                                    }) {
                                        Label("Reply", systemImage: "arrowshape.turn.up.left")
                                            .frame(maxWidth: .infinity)
                                            .padding()
                                            .background(Color.blue)
                                            .foregroundColor(.white)
                                            .cornerRadius(8)
                                    }
                                    
                                    Button(action: {
                                        showingReplyAll = true
                                    }) {
                                        Label("Reply All", systemImage: "arrowshape.turn.up.left.2")
                                            .frame(maxWidth: .infinity)
                                            .padding()
                                            .background(Color.blue)
                                            .foregroundColor(.white)
                                            .cornerRadius(8)
                                    }
                                }
                                
                                HStack(spacing: 12) {
                                    Button(action: {
                                        showingForward = true
                                    }) {
                                        Label("Forward", systemImage: "arrowshape.turn.up.right")
                                            .frame(maxWidth: .infinity)
                                            .padding()
                                            .background(Color(.systemGray6))
                                            .foregroundColor(.blue)
                                            .cornerRadius(8)
                                    }
                                    
                                    if let webLink = message.webLink, let url = URL(string: webLink) {
                                        Link(destination: url) {
                                            Label("Outlook", systemImage: "arrow.up.forward.app")
                                                .frame(maxWidth: .infinity)
                                                .padding()
                                                .background(Color(.systemGray6))
                                                .foregroundColor(.blue)
                                                .cornerRadius(8)
                                        }
                                    }
                                }
                            }
                            .padding(.top, 16)
                        }
                        .padding()
                    }
                }
            }
            .navigationTitle("Email")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
        .task {
            await loadMessage()
        }
        .sheet(isPresented: $showingReply) {
            if let message = message {
                ComposeEmailSheet(replyTo: message, accountIdentifier: accountIdentifier)
            }
        }
        .sheet(isPresented: $showingReplyAll) {
            if let message = message {
                ComposeEmailSheet(replyTo: message, replyAll: true, accountIdentifier: accountIdentifier)
            }
        }
        .sheet(isPresented: $showingForward) {
            if let message = message {
                ComposeEmailSheet(replyTo: message, forward: true, accountIdentifier: accountIdentifier)
            }
        }
    }
    
    private func loadMessage() async {
        isLoading = true
        error = nil
        
        print("📧 Loading email detail: \(messageId)")
        
        do {
            message = try await graphService.fetchMessageDetail(messageId: messageId)
            print("✅ Email detail loaded: \(message?.subject ?? "nil")")
        } catch {
            self.error = error.localizedDescription
            print("❌ Failed to load email detail: \(error)")
        }
        
        isLoading = false
    }
    
    private func extractInitials(from name: String) -> String {
        return name.split(separator: " ")
            .compactMap { $0.first }
            .map { String($0) }
            .joined()
            .uppercased()
            .prefix(2)
            .description
    }
    
    private func stripHTML(_ html: String) -> String {
        // Basic HTML stripping (could be improved with NSAttributedString)
        return html
            .replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
            .replacingOccurrences(of: "&nbsp;", with: " ")
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
