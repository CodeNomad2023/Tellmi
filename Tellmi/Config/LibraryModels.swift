import Foundation

enum LibraryItemKind: String, Codable, CaseIterable {
    case panel
    case widget
}

struct LibraryItem: Identifiable, Codable {
    let id: UUID
    var name: String
    var kind: LibraryItemKind
    var schemaVersion: String
    var rawJSON: String
    var tags: [String]
    var version: Int
    var lastUsedAt: Date?
    var createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        name: String,
        kind: LibraryItemKind,
        schemaVersion: String,
        rawJSON: String,
        tags: [String] = [],
        version: Int = 1,
        lastUsedAt: Date? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.kind = kind
        self.schemaVersion = schemaVersion
        self.rawJSON = rawJSON
        self.tags = tags
        self.version = version
        self.lastUsedAt = lastUsedAt
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}
