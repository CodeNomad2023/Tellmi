import Foundation

enum SchemaValidationError: LocalizedError {
    case invalidJSON
    case unsupportedSchemaVersion(String)
    case missingField(String)

    var errorDescription: String? {
        switch self {
        case .invalidJSON:
            return "Invalid JSON format"
        case .unsupportedSchemaVersion(let v):
            return "Unsupported schemaVersion: \(v)"
        case .missingField(let f):
            return "Missing required field: \(f)"
        }
    }
}

struct FieldValidationError: Identifiable {
    let id = UUID()
    let fieldPath: String
    let message: String
}

final class SchemaValidationService {
    static let shared = SchemaValidationService()

    private init() {}

    func validatePanelConfigV2Detailed(jsonText: String) -> [FieldValidationError] {
        var errors: [FieldValidationError] = []

        guard let data = jsonText.data(using: .utf8) else {
            return [FieldValidationError(fieldPath: "root", message: "Invalid UTF-8 JSON")]
        }

        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return [FieldValidationError(fieldPath: "root", message: "Malformed JSON")]
        }

        func req(_ key: String) {
            if object[key] == nil {
                errors.append(FieldValidationError(fieldPath: key, message: "Required field missing"))
            }
        }

        ["schemaVersion", "panelId", "tabId", "name", "source", "preview", "detail", "interaction", "style", "motion", "capabilities"].forEach(req)

        if let schemaVersion = object["schemaVersion"] as? String, schemaVersion != "2.0" {
            errors.append(FieldValidationError(fieldPath: "schemaVersion", message: "Must be '2.0'"))
        }

        if let source = object["source"] as? [String: Any] {
            if source["provider"] == nil {
                errors.append(FieldValidationError(fieldPath: "source.provider", message: "Required field missing"))
            }
            if source["resource"] == nil {
                errors.append(FieldValidationError(fieldPath: "source.resource", message: "Required field missing"))
            }
            if source["query"] == nil {
                errors.append(FieldValidationError(fieldPath: "source.query", message: "Required field missing"))
            }
        }

        return errors
    }

    func validatePanelConfigV2(jsonText: String) throws -> PanelConfigV2 {
        guard let data = jsonText.data(using: .utf8) else {
            throw SchemaValidationError.invalidJSON
        }

        let panel = try JSONDecoder().decode(PanelConfigV2.self, from: data)

        guard panel.schemaVersion == "2.0" else {
            throw SchemaValidationError.unsupportedSchemaVersion(panel.schemaVersion)
        }
        guard !panel.panelId.isEmpty else { throw SchemaValidationError.missingField("panelId") }
        guard !panel.tabId.isEmpty else { throw SchemaValidationError.missingField("tabId") }
        guard !panel.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw SchemaValidationError.missingField("name")
        }

        return panel
    }

    func validateTabConfigV2(jsonText: String) throws -> TabConfigV2 {
        guard let data = jsonText.data(using: .utf8) else {
            throw SchemaValidationError.invalidJSON
        }

        let tab = try JSONDecoder().decode(TabConfigV2.self, from: data)

        guard tab.schemaVersion == "2.0" else {
            throw SchemaValidationError.unsupportedSchemaVersion(tab.schemaVersion)
        }
        guard !tab.tabId.isEmpty else { throw SchemaValidationError.missingField("tabId") }
        guard !tab.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw SchemaValidationError.missingField("name")
        }

        return tab
    }
}
