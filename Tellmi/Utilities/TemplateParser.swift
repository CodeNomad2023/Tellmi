//
//  TemplateParser.swift
//  Tellmi
//
//  Parses template fields like "{{from.name}}" and "{{date|relative}}"
//

import Foundation

class TemplateParser {
    
    /// Extract value from item using template syntax
    /// Examples:
    ///   "{{name}}" → item["name"]
    ///   "{{from.name}}" → item["from"]["name"]
    ///   "{{date|relative}}" → format item["date"] as relative time
    static func extractValue(from item: Any, field: String) -> String {
        // Remove template markers
        let cleaned = field.replacingOccurrences(of: "{{", with: "")
                          .replacingOccurrences(of: "}}", with: "")
                          .trimmingCharacters(in: .whitespaces)
        
        // Handle empty fields gracefully
        guard !cleaned.isEmpty else {
            return ""
        }
        
        // Check for formatter: "receivedDate|relative"
        let parts = cleaned.split(separator: "|")
        guard !parts.isEmpty else {
            return ""
        }
        
        let fieldPath = String(parts[0])
        let formatter = parts.count > 1 ? String(parts[1]) : nil
        
        // Extract nested value
        guard let value = extractNested(from: item, path: fieldPath) else {
            return ""
        }
        
        // Apply formatter if specified
        return applyFormatter(value, formatter: formatter)
    }
    
    /// Extract nested field from object
    /// "from.name" → item["from"]["name"]
    private static func extractNested(from item: Any, path: String) -> Any? {
        let components = path.split(separator: ".")
        var current: Any? = item
        
        for component in components {
            let key = String(component)
            
            if let dict = current as? [String: Any] {
                current = dict[key]
            } else if let anyCodable = current as? AnyCodable {
                if let dict = anyCodable.value as? [String: Any] {
                    current = dict[key]
                } else if let nestedCodable = anyCodable.value as? AnyCodable {
                    if let dict = nestedCodable.value as? [String: Any] {
                        current = dict[key]
                    } else {
                        return nil
                    }
                } else {
                    return nil
                }
            } else {
                return nil
            }
        }
        
        return current
    }
    
    /// Apply formatter to value
    private static func applyFormatter(_ value: Any, formatter: String?) -> String {
        guard let formatter = formatter else {
            return stringValue(value)
        }
        
        switch formatter.lowercased() {
        case "relative":
            // Format date as relative time ("2 hours ago")
            if let dateString = value as? String, let date = parseDate(dateString) {
                return date.formatted(.relative(presentation: .named))
            } else if let date = value as? Date {
                return date.formatted(.relative(presentation: .named))
            }
            
        case "time":
            // Format as time only ("3:00 PM")
            if let dateString = value as? String, let date = parseDate(dateString) {
                return date.formatted(date: .omitted, time: .shortened)
            } else if let date = value as? Date {
                return date.formatted(date: .omitted, time: .shortened)
            }
            
        case "date":
            // Format as date only ("Mar 31")
            if let dateString = value as? String, let date = parseDate(dateString) {
                return date.formatted(date: .abbreviated, time: .omitted)
            } else if let date = value as? Date {
                return date.formatted(date: .abbreviated, time: .omitted)
            }
            
        case "initials":
            // Extract initials from name ("Jeff Fildey" → "JF")
            if let name = stringValue(value) as? String, !name.isEmpty {
                return name.split(separator: " ")
                    .compactMap { $0.first }
                    .map { String($0) }
                    .joined()
                    .uppercased()
                    .prefix(2)
                    .description
            }
            
        case "uppercase":
            return stringValue(value).uppercased()
            
        case "lowercase":
            return stringValue(value).lowercased()
            
        case "truncate":
            let str = stringValue(value)
            return str.count > 50 ? str.prefix(50) + "..." : str
            
        default:
            break
        }
        
        return stringValue(value)
    }
    
    /// Convert any value to string
    private static func stringValue(_ value: Any) -> String {
        if let str = value as? String {
            return str
        } else if let num = value as? NSNumber {
            return num.stringValue
        } else if let anyCodable = value as? AnyCodable {
            return stringValue(anyCodable.value)
        }
        return String(describing: value)
    }
    
    /// Parse ISO8601 date string
    private static func parseDate(_ dateString: String) -> Date? {
        let formatter = ISO8601DateFormatter()
        return formatter.date(from: dateString)
    }
}

/// Row template structure
struct RowTemplate {
    let avatar: String?
    let title: String
    let subtitle: String?
    let detail: String?
    let meta: String?
    let icon: String?
    let iconColor: String?
    let action: String?
    
    init(from dict: [String: AnyCodable]) {
        self.avatar = dict["avatar"]?.value as? String
        self.title = dict["title"]?.value as? String ?? ""
        self.subtitle = dict["subtitle"]?.value as? String
        self.detail = dict["detail"]?.value as? String
        self.meta = dict["meta"]?.value as? String
        self.icon = dict["icon"]?.value as? String
        self.iconColor = dict["iconColor"]?.value as? String
        self.action = dict["action"]?.value as? String
    }
}
