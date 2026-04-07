import Foundation

struct PanelConfigV2: Codable {
    let schemaVersion: String
    let panelId: String
    let tabId: String
    let name: String
    let aliases: [String]?
    let source: PanelSourceV2
    let preview: [String: JSONValue]
    let detail: [String: JSONValue]
    let interaction: [String: JSONValue]
    let style: [String: JSONValue]
    let motion: [String: JSONValue]
    let capabilities: [String: JSONValue]
}

struct PanelSourceV2: Codable {
    let provider: String
    let resource: String
    let accountId: String?
    let query: [String: JSONValue]?
}

struct TabConfigV2: Codable {
    let schemaVersion: String
    let tabId: String
    let name: String
    let icon: String
    let panels: [PanelConfigV2]
}

// Generic JSON value to keep schema payload extensible
indirect enum JSONValue: Codable {
    case string(String)
    case number(Double)
    case bool(Bool)
    case object([String: JSONValue])
    case array([JSONValue])
    case null

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() { self = .null }
        else if let v = try? container.decode(Bool.self) { self = .bool(v) }
        else if let v = try? container.decode(Double.self) { self = .number(v) }
        else if let v = try? container.decode(String.self) { self = .string(v) }
        else if let v = try? container.decode([String: JSONValue].self) { self = .object(v) }
        else if let v = try? container.decode([JSONValue].self) { self = .array(v) }
        else { throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unsupported JSON value") }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .string(let v): try container.encode(v)
        case .number(let v): try container.encode(v)
        case .bool(let v): try container.encode(v)
        case .object(let v): try container.encode(v)
        case .array(let v): try container.encode(v)
        case .null: try container.encodeNil()
        }
    }
}
