//
//  ScheduledContentGenerator.swift
//  Tellmi
//
//  Phase 2: generation abstraction (platform-extensible by content type).
//

import Foundation

protocol ContentGenerator {
    func generate(task: ScheduledContentTask, now: Date) async -> String
}

struct ScheduledContentGenerator {
    static let shared = ScheduledContentGenerator()

    func generate(task: ScheduledContentTask, now: Date = Date()) async -> String {
        let generator = generatorForType(task.contentType)
        return await generator.generate(task: task, now: now)
    }

    private func generatorForType(_ type: ScheduledContentType) -> ContentGenerator {
        switch type {
        case .quote:
            return QuoteGenerator()
        case .mealPlan:
            return MealPlanGenerator()
        case .summary:
            return SummaryGenerator()
        case .weatherBrief:
            return WeatherBriefGenerator()
        case .custom:
            return CustomPromptGenerator()
        }
    }
}

private struct QuoteGenerator: ContentGenerator {
    private let quotes = [
        "Progress over perfection.",
        "Small consistent steps beat giant sporadic ones.",
        "Focus is a superpower—protect it.",
        "You don't need more time. You need fewer distractions.",
        "Do the hard thing first."
    ]

    func generate(task: ScheduledContentTask, now: Date) async -> String {
        let index = abs(Calendar.current.component(.day, from: now) + Calendar.current.component(.month, from: now)) % quotes.count
        return quotes[index]
    }
}

private struct MealPlanGenerator: ContentGenerator {
    func generate(task: ScheduledContentTask, now: Date) async -> String {
        "Meal plan ready: Breakfast: Greek yogurt + berries. Lunch: Chicken salad. Dinner: Salmon + vegetables."
    }
}

private struct SummaryGenerator: ContentGenerator {
    func generate(task: ScheduledContentTask, now: Date) async -> String {
        "Daily summary: Stay focused on your top 3 priorities and close one critical task before lunch."
    }
}

private struct WeatherBriefGenerator: ContentGenerator {
    func generate(task: ScheduledContentTask, now: Date) async -> String {
        "Weather brief: Check your local forecast and plan your schedule around peak conditions."
    }
}

private struct CustomPromptGenerator: ContentGenerator {
    func generate(task: ScheduledContentTask, now: Date) async -> String {
        "Scheduled content ready: \(task.userPrompt)"
    }
}
