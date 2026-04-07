import Foundation
import Combine

final class LibraryService: ObservableObject {
    static let shared = LibraryService()

    @Published private(set) var items: [LibraryItem] = []

    private let key = "tellmi_library_items"
    private let defaults = UserDefaults.standard

    private init() {
        load()
    }

    func addItem(name: String, kind: LibraryItemKind, schemaVersion: String, rawJSON: String, tags: [String] = []) {
        let cleaned = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return }

        let item = LibraryItem(
            name: cleaned,
            kind: kind,
            schemaVersion: schemaVersion,
            rawJSON: rawJSON,
            tags: tags,
            version: 1
        )
        items.insert(item, at: 0)
        save()
    }

    func duplicateItem(id: UUID) {
        guard let source = items.first(where: { $0.id == id }) else { return }
        var clone = source
        clone = LibraryItem(
            name: source.name + " Copy",
            kind: source.kind,
            schemaVersion: source.schemaVersion,
            rawJSON: source.rawJSON,
            tags: source.tags,
            version: source.version + 1
        )
        items.insert(clone, at: 0)
        save()
    }

    func markUsed(id: UUID) {
        guard let idx = items.firstIndex(where: { $0.id == id }) else { return }
        items[idx].lastUsedAt = Date()
        save()
    }

    func deleteItem(id: UUID) {
        items.removeAll { $0.id == id }
        save()
    }

    func updateItem(_ item: LibraryItem) {
        guard let idx = items.firstIndex(where: { $0.id == item.id }) else { return }
        items[idx] = item
        items[idx].updatedAt = Date()
        save()
    }

    private func save() {
        do {
            let data = try JSONEncoder().encode(items)
            defaults.set(data, forKey: key)
        } catch {
            print("Failed to save library items: \(error)")
        }
    }

    private func load() {
        guard let data = defaults.data(forKey: key) else { return }
        do {
            items = try JSONDecoder().decode([LibraryItem].self, from: data)
        } catch {
            print("Failed to load library items: \(error)")
            items = []
        }
    }
}
