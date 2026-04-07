//
//  DataSourceManager.swift
//  Tellmi
//
//  Unified data fetching for all panel types
//

import Foundation
import Combine

class DataSourceManager: ObservableObject {
    static let shared = DataSourceManager()
    
    @Published var isLoading = false
    @Published var error: String?
    
    private let graphService = MicrosoftGraphService.shared
    private let authService = MicrosoftAuthService.shared
    
    /// Fetch data from specified source
    func fetch(source: String, endpoint: String, params: [String: Any]) async throws -> [Any] {
        isLoading = true
        defer { isLoading = false }
        
        switch source {
        case "microsoft-graph":
            return try await fetchMicrosoftGraph(endpoint: endpoint, params: params)
            
        case "apple-eventkit":
            return try await fetchEventKit(endpoint: endpoint, params: params)
            
        case "apple-reminders":
            return try await fetchReminders(endpoint: endpoint, params: params)
            
        default:
            throw DataSourceError.unsupportedSource(source)
        }
    }
    
    // MARK: - Microsoft Graph
    
    private func fetchMicrosoftGraph(endpoint: String, params: [String: Any]) async throws -> [Any] {
        // Check auth
        guard authService.hasValidAccessToken else {
            throw DataSourceError.authenticationRequired("microsoft")
        }
        
        // Parse endpoint and fetch
        if endpoint.contains("/messages") || endpoint.contains("/mailFolders") {
            return try await fetchMicrosoftEmail(endpoint: endpoint, params: params)
        }
        
        if endpoint.contains("/events") || endpoint.contains("/calendar") {
            return try await fetchMicrosoftCalendar(endpoint: endpoint, params: params)
        }
        
        if endpoint.contains("/drive") {
            return try await fetchMicrosoftFiles(endpoint: endpoint, params: params)
        }
        
        throw DataSourceError.unsupportedEndpoint(endpoint)
    }
    
    private func fetchMicrosoftEmail(endpoint: String, params: [String: Any]) async throws -> [Any] {
        let folderId = params["folderId"] as? String ?? "inbox"
        let top = params["top"] as? Int ?? 50
        let skip = params["skip"] as? Int ?? 0
        
        // Get folder by name or ID
        let folders = try await graphService.fetchMailFolders()
        let folder: MicrosoftMailFolder
        
        if let found = folders.first(where: { $0.id == folderId || $0.displayName.lowercased().contains(folderId.lowercased()) }) {
            folder = found
        } else if let inbox = folders.first(where: { $0.displayName.lowercased().contains("inbox") }) {
            folder = inbox
        } else {
            throw DataSourceError.folderNotFound(folderId)
        }
        
        // Fetch messages
        let messages = try await graphService.fetchMessages(folderId: folder.id, top: top)
        
        // Convert to dictionaries for template parsing
        return messages.map { message -> [String: Any] in
            var dict: [String: Any] = [
                "id": message.id,
                "subject": message.subject,
                "bodyPreview": message.bodyPreview,
                "receivedDateTime": message.receivedDateTime,
                "isRead": message.isRead
            ]
            
            if let from = message.from {
                let senderName = from.emailAddress.name ?? from.emailAddress.address ?? "Unknown"
                dict["from"] = [
                    "name": senderName,
                    "address": from.emailAddress.address ?? "",
                    "initials": extractInitials(from: senderName)
                ]
            } else {
                dict["from"] = [
                    "name": "Draft",
                    "address": "",
                    "initials": "D"
                ]
            }
            
            return dict
        }
    }
    
    private func fetchMicrosoftCalendar(endpoint: String, params: [String: Any]) async throws -> [Any] {
        // TODO: Implement when calendar integration needed
        throw DataSourceError.notImplemented("Microsoft Calendar")
    }
    
    private func fetchMicrosoftFiles(endpoint: String, params: [String: Any]) async throws -> [Any] {
        // TODO: Implement when files integration needed
        throw DataSourceError.notImplemented("Microsoft Files")
    }
    
    // MARK: - Apple EventKit
    
    private func fetchEventKit(endpoint: String, params: [String: Any]) async throws -> [Any] {
        // TODO: Implement Apple Calendar integration
        throw DataSourceError.notImplemented("Apple Calendar")
    }
    
    // MARK: - Apple Reminders
    
    private func fetchReminders(endpoint: String, params: [String: Any]) async throws -> [Any] {
        // TODO: Implement Apple Reminders integration
        throw DataSourceError.notImplemented("Apple Reminders")
    }
    
    // MARK: - Helpers
    
    private func extractInitials(from name: String) -> String {
        return name.split(separator: " ")
            .compactMap { $0.first }
            .map { String($0) }
            .joined()
            .uppercased()
            .prefix(2)
            .description
    }
}

// MARK: - Errors

enum DataSourceError: LocalizedError {
    case unsupportedSource(String)
    case unsupportedEndpoint(String)
    case authenticationRequired(String)
    case folderNotFound(String)
    case notImplemented(String)
    
    var errorDescription: String? {
        switch self {
        case .unsupportedSource(let source):
            return "Unsupported data source: \(source)"
        case .unsupportedEndpoint(let endpoint):
            return "Unsupported endpoint: \(endpoint)"
        case .authenticationRequired(let provider):
            return "Authentication required for \(provider)"
        case .folderNotFound(let folder):
            return "Folder not found: \(folder)"
        case .notImplemented(let feature):
            return "Not yet implemented: \(feature)"
        }
    }
}
