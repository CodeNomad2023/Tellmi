//
//  ScheduleParser.swift
//  Tellmi
//
//  Parses natural language scheduling requests into structured tasks.
//

import Foundation

struct ParsedScheduledRequest {
    let contentType: ScheduledContentType
    let schedule: ScheduledContentSchedule
}

enum ScheduleParserError: Error, LocalizedError {
    case unsupported

    var errorDescription: String? {
        switch self {
        case .unsupported:
            return "I couldn't detect a schedule in that request. Try: 'Send me a quote every morning at 7am.'"
        }
    }
}

struct ScheduleParser {
    static func parse(_ text: String) throws -> ParsedScheduledRequest {
        let lower = text.lowercased()

        let hasScheduleIntent = lower.contains("every")
            || lower.contains("daily")
            || lower.contains("weekly")
            || lower.contains("each ")
            || lower.contains("weekdays")
            || lower.contains("weekends")

        guard hasScheduleIntent else {
            throw ScheduleParserError.unsupported
        }

        let contentType = inferContentType(lower)
        let time = parseTime(lower) ?? ScheduledTimeOfDay(hour: 7, minute: 0)

        if let days = parseWeekdays(lower) {
            return ParsedScheduledRequest(
                contentType: contentType,
                schedule: ScheduledContentSchedule(
                    frequency: .weekly,
                    time: time,
                    daysOfWeek: days
                )
            )
        }

        return ParsedScheduledRequest(
            contentType: contentType,
            schedule: ScheduledContentSchedule(
                frequency: .daily,
                time: time,
                daysOfWeek: nil
            )
        )
    }

    private static func inferContentType(_ lower: String) -> ScheduledContentType {
        if lower.contains("quote") || lower.contains("motivat") { return .quote }
        if lower.contains("meal") || lower.contains("grocery") { return .mealPlan }
        if lower.contains("summary") || lower.contains("recap") { return .summary }
        if lower.contains("weather") || lower.contains("forecast") { return .weatherBrief }
        return .custom
    }

    private static func parseWeekdays(_ lower: String) -> [Int]? {
        // 1=Sunday ... 7=Saturday
        if lower.contains("weekdays") {
            return [2, 3, 4, 5, 6]
        }
        if lower.contains("weekends") {
            return [1, 7]
        }

        let mapping: [String: Int] = [
            "sunday": 1,
            "monday": 2,
            "tuesday": 3,
            "wednesday": 4,
            "thursday": 5,
            "friday": 6,
            "saturday": 7
        ]

        var found: [Int] = []
        for (name, value) in mapping where lower.contains(name) {
            found.append(value)
        }

        return found.isEmpty ? nil : found.sorted()
    }

    private static func parseTime(_ lower: String) -> ScheduledTimeOfDay? {
        if lower.contains("morning") { return ScheduledTimeOfDay(hour: 7, minute: 0) }
        if lower.contains("afternoon") { return ScheduledTimeOfDay(hour: 15, minute: 0) }
        if lower.contains("evening") || lower.contains("tonight") { return ScheduledTimeOfDay(hour: 20, minute: 0) }
        if lower.contains("noon") { return ScheduledTimeOfDay(hour: 12, minute: 0) }
        if lower.contains("midnight") { return ScheduledTimeOfDay(hour: 0, minute: 0) }

        // Match times like 7am, 7:30am, 19:15, 7 pm
        let pattern = #"\b(\d{1,2})(?::(\d{2}))?\s*(am|pm)?\b"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) else {
            return nil
        }

        let ns = lower as NSString
        let range = NSRange(location: 0, length: ns.length)

        guard let match = regex.firstMatch(in: lower, options: [], range: range) else {
            return nil
        }

        let hourString = ns.substring(with: match.range(at: 1))
        let minuteString = match.range(at: 2).location != NSNotFound ? ns.substring(with: match.range(at: 2)) : "0"
        let ampm = match.range(at: 3).location != NSNotFound ? ns.substring(with: match.range(at: 3)).lowercased() : nil

        guard var hour = Int(hourString), let minute = Int(minuteString), minute >= 0, minute < 60 else {
            return nil
        }

        if let ampm {
            if ampm == "pm" && hour < 12 { hour += 12 }
            if ampm == "am" && hour == 12 { hour = 0 }
        }

        guard hour >= 0 && hour < 24 else { return nil }
        return ScheduledTimeOfDay(hour: hour, minute: minute)
    }
}
