//
//  MicrosoftGraphService.swift
//  Tellmi
//
//  Minimal Microsoft Graph client for email tab scaffold.
//  Uses a stored access token for immediate MVP testing.
//

import Foundation

final class MicrosoftGraphService {
    static let shared = MicrosoftGraphService()

    private let baseURL = "https://graph.microsoft.com/v1.0"
    private let authService = MicrosoftAuthService.shared

    var hasAccessToken: Bool {
        authService.hasValidAccessToken
    }

    func hasAccessToken(for accountId: String?) -> Bool {
        authService.hasValidAccessToken(for: accountId)
    }

    // Backward-compatible bridge (used by any old callers)
    func setAccessToken(_ token: String) {
        UserDefaults.standard.set(token.trimmingCharacters(in: .whitespacesAndNewlines), forKey: "microsoft_graph_access_token")
    }

    func clearAccessToken() {
        authService.signOut()
    }

    func fetchMailFolders(accountId: String? = nil) async throws -> [MicrosoftMailFolder] {
        try await request(
            path: "/me/mailFolders?$select=id,displayName,unreadItemCount&$top=50",
            as: MicrosoftFoldersResponse.self,
            accountId: accountId
        ).value
    }

    func fetchMessages(folderId: String, top: Int = 30, accountId: String? = nil) async throws -> [MicrosoftMessage] {
        let encodedFolderId = folderId.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? folderId
        let path = "/me/mailFolders/\(encodedFolderId)/messages?$top=\(top)&$orderby=receivedDateTime desc&$select=id,subject,bodyPreview,body,receivedDateTime,sentDateTime,isRead,from,toRecipients,webLink"

        return try await request(path: path, as: MicrosoftMessagesResponse.self, accountId: accountId).value
    }

    func fetchMessageDetail(messageId: String, accountId: String? = nil) async throws -> MicrosoftMessageDetail {
        let encoded = messageId.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? messageId
        let path = "/me/messages/\(encoded)?$select=id,subject,bodyPreview,body,receivedDateTime,sentDateTime,isRead,from,toRecipients,ccRecipients,webLink"
        return try await request(path: path, as: MicrosoftMessageDetail.self, accountId: accountId)
    }

    func markMessageRead(messageId: String, isRead: Bool, accountId: String? = nil) async throws {
        let encoded = messageId.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? messageId
        let path = "/me/messages/\(encoded)"
        let body = ["isRead": isRead]
        try await requestNoContent(path: path, method: "PATCH", jsonBody: body, accountId: accountId)
    }

    func deleteMessage(messageId: String, accountId: String? = nil) async throws {
        let encoded = messageId.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? messageId
        let path = "/me/messages/\(encoded)"
        try await requestNoContent(path: path, method: "DELETE", jsonBody: nil, accountId: accountId)
    }

    func sendMail(
        to: String,
        cc: String = "",
        bcc: String = "",
        subject: String,
        body: String,
        attachments: [MicrosoftMailAttachment] = [],
        accountId: String? = nil
    ) async throws {
        let toRecipients = parseRecipientList(to)
        let ccRecipients = parseRecipientList(cc)
        let bccRecipients = parseRecipientList(bcc)

        var message: [String: Any] = [
            "subject": subject,
            "body": [
                "contentType": "Text",
                "content": body
            ],
            "toRecipients": toRecipients
        ]

        if !ccRecipients.isEmpty {
            message["ccRecipients"] = ccRecipients
        }

        if !bccRecipients.isEmpty {
            message["bccRecipients"] = bccRecipients
        }

        if !attachments.isEmpty {
            message["attachments"] = attachments.map { attachment in
                [
                    "@odata.type": "#microsoft.graph.fileAttachment",
                    "name": attachment.name,
                    "contentType": attachment.contentType,
                    "contentBytes": attachment.contentBase64
                ]
            }
        }

        let payload: [String: Any] = [
            "message": message,
            "saveToSentItems": true
        ]

        try await requestNoContent(path: "/me/sendMail", method: "POST", jsonBody: payload, accountId: accountId)
    }

    func fetchOneDriveItems(query: String? = nil, top: Int = 50, accountId: String? = nil) async throws -> [OneDriveItem] {
        var path = "/me/drive/root/children?$top=\(top)&$select=id,name,size,file,folder,lastModifiedDateTime,webUrl"
        if let query, !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let encoded = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? query
            path = "/me/drive/root/search(q='\(encoded)')?$top=\(top)&$select=id,name,size,file,folder,lastModifiedDateTime,webUrl"
        }
        return try await request(path: path, as: OneDriveItemsResponse.self, accountId: accountId).value
    }

    func fetchOneDriveChildren(parentItemId: String?, top: Int = 100, accountId: String? = nil) async throws -> [OneDriveItem] {
        let path: String
        if let parentItemId, !parentItemId.isEmpty {
            let encoded = parentItemId.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? parentItemId
            path = "/me/drive/items/\(encoded)/children?$top=\(top)&$select=id,name,size,file,folder,lastModifiedDateTime,webUrl"
        } else {
            path = "/me/drive/root/children?$top=\(top)&$select=id,name,size,file,folder,lastModifiedDateTime,webUrl"
        }
        return try await request(path: path, as: OneDriveItemsResponse.self, accountId: accountId).value
    }

    func downloadOneDriveFile(itemId: String, accountId: String? = nil) async throws -> Data {
        guard let token = authService.getAccessToken(for: accountId), !token.isEmpty else {
            throw MicrosoftGraphError.missingToken
        }

        let encoded = itemId.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? itemId
        guard let url = URL(string: baseURL + "/me/drive/items/\(encoded)/content") else {
            throw MicrosoftGraphError.invalidURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw MicrosoftGraphError.invalidResponse
        }

        switch http.statusCode {
        case 200...299:
            return data
        case 401:
            throw MicrosoftGraphError.unauthorized
        default:
            let body = String(data: data, encoding: .utf8) ?? "<no body>"
            throw MicrosoftGraphError.requestFailed(code: http.statusCode, body: body)
        }
    }

    func fetchRecipientSuggestions(query: String, limit: Int = 8, accountId: String? = nil) async throws -> [MicrosoftEmailAddress] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return [] }

        let path = "/me/mailFolders/sentitems/messages?$top=40&$orderby=sentDateTime desc&$select=toRecipients"
        let sent = try await request(path: path, as: MicrosoftMessagesResponse.self, accountId: accountId).value

        var unique: [String: MicrosoftEmailAddress] = [:]
        for message in sent {
            for recipient in message.toRecipients ?? [] {
                let email = recipient.emailAddress
                let address = (email.address ?? "").lowercased()
                guard !address.isEmpty else { continue }
                if address.contains(q.lowercased()) || (email.name?.lowercased().contains(q.lowercased()) ?? false) {
                    unique[address] = email
                }
            }
        }

        return Array(unique.values).sorted {
            ($0.name ?? $0.address ?? "") < ($1.name ?? $1.address ?? "")
        }.prefix(limit).map { $0 }
    }

    // MARK: - Calendar

    func fetchCalendarEvents(startDate: Date? = nil, endDate: Date? = nil, top: Int = 50, accountId: String? = nil) async throws -> [MicrosoftCalendarEvent] {
        let start = startDate ?? Date()
        let end = endDate ?? Calendar.current.date(byAdding: .day, value: 7, to: start) ?? start

        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]

        let startStr = formatter.string(from: start)
        let endStr = formatter.string(from: end)

        let path = "/me/calendar/calendarView?startDateTime=\(startStr)&endDateTime=\(endStr)&$top=\(top)&$orderby=start/dateTime&$select=id,subject,start,end,location,isAllDay,webLink,bodyPreview"

        return try await request(path: path, as: MicrosoftCalendarEventsResponse.self, accountId: accountId).value
    }

    // MARK: - To Do (Tasks)

    func fetchToDoLists(accountId: String? = nil) async throws -> [MicrosoftToDoList] {
        let path = "/me/todo/lists"
        return try await requestBeta(path: path, as: MicrosoftToDoListsResponse.self, accountId: accountId).value
    }

    func fetchToDoTasks(listId: String, top: Int = 50, accountId: String? = nil) async throws -> [MicrosoftToDoTask] {
        let encoded = listId.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? listId
        let path = "/me/todo/lists/\(encoded)/tasks"
        return try await requestBeta(path: path, as: MicrosoftToDoTasksResponse.self, accountId: accountId).value
    }

    func updateToDoTaskStatus(listId: String, taskId: String, status: String, accountId: String? = nil) async throws {
        let encodedList = listId.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? listId
        let encodedTask = taskId.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? taskId
        let path = "/me/todo/lists/\(encodedList)/tasks/\(encodedTask)"
        let body = ["status": status]
        try await requestNoContentBeta(path: path, method: "PATCH", jsonBody: body, accountId: accountId)
    }
    
    private func requestNoContentBeta(path: String, method: String, jsonBody: [String: Any]?, accountId: String? = nil) async throws {
        guard let token = authService.getAccessToken(for: accountId), !token.isEmpty else {
            throw MicrosoftGraphError.missingToken
        }

        guard let url = URL(string: "https://graph.microsoft.com/beta" + path) else {
            throw MicrosoftGraphError.invalidURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        if let jsonBody {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONSerialization.data(withJSONObject: jsonBody)
        }

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let http = response as? HTTPURLResponse else {
            throw MicrosoftGraphError.invalidResponse
        }

        switch http.statusCode {
        case 200...299:
            return
        case 401:
            throw MicrosoftGraphError.unauthorized
        default:
            let body = String(data: data, encoding: .utf8) ?? "<no body>"
            throw MicrosoftGraphError.requestFailed(code: http.statusCode, body: body)
        }
    }

    private func parseRecipientList(_ raw: String) -> [[String: [String: String]]] {
        raw
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .map { ["emailAddress": ["address": $0]] }
    }

    // MARK: - Networking

    private func requestBeta<T: Decodable>(path: String, as type: T.Type, accountId: String? = nil) async throws -> T {
        guard let token = authService.getAccessToken(for: accountId), !token.isEmpty else {
            throw MicrosoftGraphError.missingToken
        }

        guard let url = URL(string: "https://graph.microsoft.com/beta" + path) else {
            throw MicrosoftGraphError.invalidURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let http = response as? HTTPURLResponse else {
            throw MicrosoftGraphError.invalidResponse
        }

        switch http.statusCode {
        case 200...299:
            return try JSONDecoder.microsoftGraph.decode(T.self, from: data)
        case 401:
            throw MicrosoftGraphError.unauthorized
        default:
            let body = String(data: data, encoding: .utf8) ?? "<no body>"
            throw MicrosoftGraphError.requestFailed(code: http.statusCode, body: body)
        }
    }

    private func request<T: Decodable>(path: String, as type: T.Type, accountId: String? = nil) async throws -> T {
        guard let token = authService.getAccessToken(for: accountId), !token.isEmpty else {
            throw MicrosoftGraphError.missingToken
        }

        guard let url = URL(string: baseURL + path) else {
            throw MicrosoftGraphError.invalidURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let http = response as? HTTPURLResponse else {
            throw MicrosoftGraphError.invalidResponse
        }

        switch http.statusCode {
        case 200...299:
            return try JSONDecoder.microsoftGraph.decode(T.self, from: data)
        case 401:
            throw MicrosoftGraphError.unauthorized
        default:
            let body = String(data: data, encoding: .utf8) ?? "<no body>"
            throw MicrosoftGraphError.requestFailed(code: http.statusCode, body: body)
        }
    }

    private func requestNoContent(path: String, method: String, jsonBody: [String: Any]?, accountId: String? = nil) async throws {
        guard let token = authService.getAccessToken(for: accountId), !token.isEmpty else {
            throw MicrosoftGraphError.missingToken
        }

        guard let url = URL(string: baseURL + path) else {
            throw MicrosoftGraphError.invalidURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        if let jsonBody {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONSerialization.data(withJSONObject: jsonBody)
        }

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let http = response as? HTTPURLResponse else {
            throw MicrosoftGraphError.invalidResponse
        }

        switch http.statusCode {
        case 200...299:
            return
        case 401:
            throw MicrosoftGraphError.unauthorized
        default:
            let body = String(data: data, encoding: .utf8) ?? "<no body>"
            throw MicrosoftGraphError.requestFailed(code: http.statusCode, body: body)
        }
    }
}

// MARK: - Models

struct MicrosoftFoldersResponse: Decodable {
    let value: [MicrosoftMailFolder]
}

struct MicrosoftMessagesResponse: Decodable {
    let value: [MicrosoftMessage]
}

struct MicrosoftMailFolder: Decodable, Identifiable {
    let id: String
    let displayName: String
    let unreadItemCount: Int?
}

struct MicrosoftMessage: Decodable, Identifiable {
    let id: String
    let subject: String?
    let bodyPreview: String?
    let receivedDateTime: Date?
    let sentDateTime: Date?
    let isRead: Bool?
    let from: MicrosoftSender?
    let toRecipients: [MicrosoftRecipient]?
    let webLink: String?
}

struct MicrosoftMessageDetail: Decodable, Identifiable {
    let id: String
    let subject: String?
    let bodyPreview: String?
    let body: MicrosoftMessageBody?
    let receivedDateTime: Date?
    let sentDateTime: Date?
    let isRead: Bool?
    let from: MicrosoftSender?
    let toRecipients: [MicrosoftRecipient]?
    let ccRecipients: [MicrosoftRecipient]?
    let webLink: String?
}

struct MicrosoftMessageBody: Decodable {
    let contentType: String?
    let content: String?
}

struct MicrosoftSender: Decodable {
    let emailAddress: MicrosoftEmailAddress
}

struct MicrosoftRecipient: Decodable {
    let emailAddress: MicrosoftEmailAddress
}

struct MicrosoftEmailAddress: Decodable {
    let name: String?
    let address: String?
}

struct OneDriveItemsResponse: Decodable {
    let value: [OneDriveItem]
}

struct OneDriveItem: Decodable, Identifiable {
    let id: String
    let name: String
    let size: Int?
    let file: OneDriveFileFacet?
    let folder: OneDriveFolderFacet?
    let lastModifiedDateTime: Date?
    let webUrl: String?

    var isFolder: Bool { folder != nil }
    var isFile: Bool { file != nil }
}

struct OneDriveFileFacet: Decodable {
    let mimeType: String?
}

struct OneDriveFolderFacet: Decodable {
    let childCount: Int?
}

struct MicrosoftMailAttachment {
    let name: String
    let contentType: String
    let contentBase64: String
}

// MARK: - Calendar Models

struct MicrosoftCalendarEventsResponse: Decodable {
    let value: [MicrosoftCalendarEvent]
}

struct MicrosoftCalendarEvent: Decodable, Identifiable {
    let id: String
    let subject: String?
    let start: MicrosoftDateTime?
    let end: MicrosoftDateTime?
    let location: MicrosoftLocation?
    let isAllDay: Bool?
    let webLink: String?
    let bodyPreview: String?
}

struct MicrosoftDateTime: Decodable {
    let dateTime: String?
    let timeZone: String?
}

struct MicrosoftLocation: Decodable {
    let displayName: String?
}

// MARK: - To Do Models

struct MicrosoftToDoListsResponse: Decodable {
    let value: [MicrosoftToDoList]
}

struct MicrosoftToDoList: Decodable, Identifiable {
    let id: String
    let displayName: String?
    
    enum CodingKeys: String, CodingKey {
        case id, displayName
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        displayName = try? container.decode(String.self, forKey: .displayName)
    }
}

struct MicrosoftToDoTasksResponse: Decodable {
    let value: [MicrosoftToDoTask]
}

struct MicrosoftToDoTask: Decodable, Identifiable {
    let id: String
    let title: String?
    let status: String?
    let importance: String?
    let body: MicrosoftItemBody?
    let dueDateTime: MicrosoftDateTime?
    let createdDateTime: Date?
    let lastModifiedDateTime: Date?
}

struct MicrosoftItemBody: Decodable {
    let content: String?
    let contentType: String?
}

// MARK: - Errors

enum MicrosoftGraphError: LocalizedError {
    case missingToken
    case invalidURL
    case invalidResponse
    case unauthorized
    case requestFailed(code: Int, body: String)

    var errorDescription: String? {
        switch self {
        case .missingToken:
            return "Microsoft access token is missing."
        case .invalidURL:
            return "Invalid Microsoft Graph URL."
        case .invalidResponse:
            return "Invalid response from Microsoft Graph."
        case .unauthorized:
            return "Microsoft token expired or unauthorized (401)."
        case .requestFailed(let code, let body):
            return "Microsoft Graph request failed (\(code)): \(body)"
        }
    }
}

private extension JSONDecoder {
    static var microsoftGraph: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
