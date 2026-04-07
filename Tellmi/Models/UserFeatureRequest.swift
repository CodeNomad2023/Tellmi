//
//  UserFeatureRequest.swift
//  Tellmi
//
//  Tracks user-requested features for notification when available
//

import Foundation

struct UserFeatureRequest: Identifiable, Codable, Hashable {
    let id: UUID
    let featureName: String
    let userPrompt: String
    let requestedAt: Date
    var status: RequestStatus
    var availableSince: Date?
    var notified: Bool
    
    init(
        id: UUID = UUID(),
        featureName: String,
        userPrompt: String,
        requestedAt: Date = Date(),
        status: RequestStatus = .pending,
        availableSince: Date? = nil,
        notified: Bool = false
    ) {
        self.id = id
        self.featureName = featureName
        self.userPrompt = userPrompt
        self.requestedAt = requestedAt
        self.status = status
        self.availableSince = availableSince
        self.notified = notified
    }
    
    enum RequestStatus: String, Codable, CaseIterable {
        case pending = "Pending"
        case inProgress = "In Progress"
        case available = "Available"
        case dismissed = "Dismissed"
    }
    
    var displayTimestamp: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .full
        return formatter.localizedString(for: requestedAt, relativeTo: Date())
    }
}
