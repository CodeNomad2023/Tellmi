//
//  IntegrationManager.swift
//  Tellmi
//
//  Data fetching layer - connects to Apple Calendar, Reminders, Health, Contacts, Photos.
//  Phase 1: Native iOS only. Phase 2+: Third-party APIs.
//

import Foundation
import Combine
import EventKit
import HealthKit
import Contacts

class IntegrationManager: ObservableObject {
    static let shared = IntegrationManager()
    
    @Published var isCalendarAuthorized = false
    @Published var isRemindersAuthorized = false
    @Published var isHealthAuthorized = false
    @Published var isContactsAuthorized = false
    
    private let eventStore = EKEventStore()
    private let healthStore = HKHealthStore()
    private let contactStore = CNContactStore()
    
    init() {
        checkAuthorizations()
    }
    
    // MARK: - Authorization
    
    func checkAuthorizations() {
        isCalendarAuthorized = EKEventStore.authorizationStatus(for: .event) == .fullAccess
        isRemindersAuthorized = EKEventStore.authorizationStatus(for: .reminder) == .fullAccess
        isContactsAuthorized = CNContactStore.authorizationStatus(for: .contacts) == .authorized
        
        if HKHealthStore.isHealthDataAvailable() {
            let types = Set([HKObjectType.quantityType(forIdentifier: .stepCount)!])
            healthStore.getRequestStatusForAuthorization(toShare: [], read: types) { status, error in
                DispatchQueue.main.async {
                    self.isHealthAuthorized = status == .unnecessary
                }
            }
        }
    }
    
    func requestCalendarAccess() async throws {
        let granted = try await eventStore.requestFullAccessToEvents()
        await MainActor.run {
            isCalendarAuthorized = granted
        }
    }
    
    func requestRemindersAccess() async throws {
        let granted = try await eventStore.requestFullAccessToReminders()
        await MainActor.run {
            isRemindersAuthorized = granted
        }
    }
    
    func requestHealthAccess() async throws {
        guard HKHealthStore.isHealthDataAvailable() else { return }
        
        let types: Set<HKSampleType> = [
            HKObjectType.quantityType(forIdentifier: .stepCount)!,
            HKObjectType.quantityType(forIdentifier: .dietaryWater)!,
            HKObjectType.categoryType(forIdentifier: .sleepAnalysis)!
        ]
        
        try await healthStore.requestAuthorization(toShare: [], read: types)
        await MainActor.run {
            isHealthAuthorized = true
        }
    }
    
    func requestContactsAccess() async throws {
        let granted = try await contactStore.requestAccess(for: .contacts)
        await MainActor.run {
            isContactsAuthorized = granted
        }
    }
    
    // MARK: - Calendar Integration
    
    func fetchCalendarEvents(startDate: Date? = nil, endDate: Date? = nil, limit: Int? = nil) -> [DataPoint] {
        guard isCalendarAuthorized else { return [] }
        
        let start = startDate ?? Date()
        let end = endDate ?? Calendar.current.date(byAdding: .day, value: 7, to: start)!
        
        let predicate = eventStore.predicateForEvents(withStart: start, end: end, calendars: nil)
        let events = eventStore.events(matching: predicate)
        
        let limitedEvents = limit.map { Array(events.prefix($0)) } ?? events
        
        return limitedEvents.map { event in
            DataPoint(
                id: UUID(),
                value: .event(EventData(
                    id: event.eventIdentifier,
                    title: event.title ?? "Untitled",
                    startDate: event.startDate,
                    endDate: event.endDate,
                    calendarName: event.calendar.title,
                    calendarColor: event.calendar.cgColor.map { rgbColorToHex($0) } ?? "#007AFF",
                    location: event.location,
                    notes: event.notes,
                    isAllDay: event.isAllDay,
                    source: .appleCalendar,
                    sourceIdentifier: event.eventIdentifier
                )),
                metadata: [
                    "calendar": event.calendar.title,
                    "startTime": formatTime(event.startDate),
                    "endTime": formatTime(event.endDate)
                ]
            )
        }
    }
    
    func createCalendarEvent(title: String, startDate: Date, endDate: Date, calendar: String?) throws {
        guard isCalendarAuthorized else {
            throw IntegrationError.notAuthorized
        }
        
        let event = EKEvent(eventStore: eventStore)
        event.title = title
        event.startDate = startDate
        event.endDate = endDate
        event.calendar = eventStore.defaultCalendarForNewEvents
        
        try eventStore.save(event, span: .thisEvent)
    }
    
    // MARK: - Reminders Integration
    
    func fetchReminders(completed: Bool? = nil, limit: Int? = nil) async -> [DataPoint] {
        guard isRemindersAuthorized else { return [] }
        
        let predicate = eventStore.predicateForReminders(in: nil)
        
        return await withCheckedContinuation { continuation in
            eventStore.fetchReminders(matching: predicate) { reminders in
                guard let reminders = reminders else {
                    continuation.resume(returning: [])
                    return
                }
                
                var filtered = reminders
                if let completed = completed {
                    filtered = reminders.filter { $0.isCompleted == completed }
                }
                
                let limited = limit.map { Array(filtered.prefix($0)) } ?? filtered
                
                let dataPoints = limited.map { reminder in
                    DataPoint(
                        id: UUID(),
                        value: .task(TaskData(
                            id: reminder.calendarItemIdentifier,
                            title: reminder.title ?? "Untitled",
                            isCompleted: reminder.isCompleted,
                            dueDate: reminder.dueDateComponents?.date,
                            priority: self.priorityString(reminder.priority),
                            notes: reminder.notes,
                            source: .appleReminders,
                            sourceIdentifier: reminder.calendarItemIdentifier
                        )),
                        metadata: [
                            "completed": reminder.isCompleted ? "true" : "false",
                            "priority": self.priorityString(reminder.priority)
                        ]
                    )
                }
                
                continuation.resume(returning: dataPoints)
            }
        }
    }
    
    func createReminder(title: String, dueDate: Date?, priority: Int?) throws {
        guard isRemindersAuthorized else {
            throw IntegrationError.notAuthorized
        }
        
        let reminder = EKReminder(eventStore: eventStore)
        reminder.title = title
        reminder.calendar = eventStore.defaultCalendarForNewReminders()
        
        if let dueDate = dueDate {
            reminder.dueDateComponents = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: dueDate)
        }
        
        if let priority = priority {
            reminder.priority = priority
        }
        
        try eventStore.save(reminder, commit: true)
    }
    
    // MARK: - Health Integration
    
    func fetchSteps(days: Int = 7) async -> [DataPoint] {
        guard isHealthAuthorized,
              let stepType = HKObjectType.quantityType(forIdentifier: .stepCount) else {
            return []
        }
        
        let endDate = Date()
        let startDate = Calendar.current.date(byAdding: .day, value: -days, to: endDate)!
        
        let predicate = HKQuery.predicateForSamples(withStart: startDate, end: endDate, options: .strictStartDate)
        
        return await withCheckedContinuation { continuation in
            let query = HKStatisticsQuery(
                quantityType: stepType,
                quantitySamplePredicate: predicate,
                options: .cumulativeSum
            ) { _, result, _ in
                guard let result = result,
                      let sum = result.sumQuantity() else {
                    continuation.resume(returning: [])
                    return
                }
                
                let steps = sum.doubleValue(for: HKUnit.count())
                
                let dataPoint = DataPoint(
                    id: UUID(),
                    value: .number(steps),
                    metadata: [
                        "current": String(Int(steps)),
                        "goal": "10000",
                        "unit": "steps"
                    ]
                )
                
                continuation.resume(returning: [dataPoint])
            }
            
            healthStore.execute(query)
        }
    }
    
    func fetchWater(days: Int = 1) async -> [DataPoint] {
        guard isHealthAuthorized,
              let waterType = HKObjectType.quantityType(forIdentifier: .dietaryWater) else {
            return []
        }
        
        let endDate = Date()
        let startDate = Calendar.current.date(byAdding: .day, value: -days, to: endDate)!
        
        let predicate = HKQuery.predicateForSamples(withStart: startDate, end: endDate, options: .strictStartDate)
        
        return await withCheckedContinuation { continuation in
            let query = HKStatisticsQuery(
                quantityType: waterType,
                quantitySamplePredicate: predicate,
                options: .cumulativeSum
            ) { _, result, _ in
                guard let result = result,
                      let sum = result.sumQuantity() else {
                    continuation.resume(returning: [])
                    return
                }
                
                let water = sum.doubleValue(for: HKUnit.fluidOunceUS())
                
                let dataPoint = DataPoint(
                    id: UUID(),
                    value: .number(water),
                    metadata: [
                        "current": String(Int(water)),
                        "goal": "64",
                        "unit": "oz"
                    ]
                )
                
                continuation.resume(returning: [dataPoint])
            }
            
            healthStore.execute(query)
        }
    }
    
    // MARK: - Contacts Integration
    
    func fetchContacts(limit: Int? = nil) throws -> [DataPoint] {
        guard isContactsAuthorized else {
            throw IntegrationError.notAuthorized
        }
        
        let keys = [
            CNContactGivenNameKey,
            CNContactFamilyNameKey,
            CNContactEmailAddressesKey,
            CNContactPhoneNumbersKey,
            CNContactImageDataKey
        ] as [CNKeyDescriptor]
        
        let request = CNContactFetchRequest(keysToFetch: keys)
        
        var contacts: [CNContact] = []
        try contactStore.enumerateContacts(with: request) { contact, _ in
            contacts.append(contact)
        }
        
        let limited = limit.map { Array(contacts.prefix($0)) } ?? contacts
        
        return limited.map { contact in
            DataPoint(
                id: UUID(),
                value: .text("\(contact.givenName) \(contact.familyName)"),
                metadata: [
                    "name": "\(contact.givenName) \(contact.familyName)",
                    "email": contact.emailAddresses.first?.value as String? ?? "",
                    "phone": contact.phoneNumbers.first?.value.stringValue ?? ""
                ]
            )
        }
    }
    
    // MARK: - Data Fetching Router
    
    func fetchData(source: DataSource, filters: [DataFilter]? = nil, limit: Int? = nil) async -> [DataPoint] {
        switch source {
        case .integration(let name, let method):
            return await fetchFromIntegration(name: name, method: method, filters: filters, limit: limit)
        case .staticValue(let value):
            return [DataPoint(id: UUID(), value: .text(value), metadata: [:])]
        case .computed(_ ):
            // Will implement computed expressions in Week 3
            return []
        default:
            // For manual, platform, scheduled, intelligence, etc - no fetching needed
            return []
        }
    }
    
    private func fetchFromIntegration(name: String, method: String, filters: [DataFilter]?, limit: Int?) async -> [DataPoint] {
        switch name {
        case "appleCalendar":
            return fetchCalendarEvents(limit: limit)
            
        case "appleReminders":
            return await fetchReminders(limit: limit)
            
        case "appleHealth":
            if method == "fetchSteps" {
                return await fetchSteps()
            } else if method == "fetchWater" {
                return await fetchWater()
            }
            return []
            
        case "appleContacts":
            return (try? fetchContacts(limit: limit)) ?? []
            
        default:
            return []
        }
    }
    
    // MARK: - Helpers
    
    private func formatTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
    
    private func priorityString(_ priority: Int) -> String {
        switch priority {
        case 1...4: return "high"
        case 5: return "medium"
        default: return "low"
        }
    }
    
    private func rgbColorToHex(_ color: CGColor) -> String {
        guard let components = color.components, components.count >= 3 else {
            return "#007AFF"
        }
        
        let r = Int(components[0] * 255)
        let g = Int(components[1] * 255)
        let b = Int(components[2] * 255)
        
        return String(format: "#%02X%02X%02X", r, g, b)
    }
}

// MARK: - Data Models

struct DataPoint: Identifiable, Codable {
    let id: UUID
    let value: DataValue
    var metadata: [String: String]
}

enum DataValue: Codable {
    case event(EventData)
    case task(TaskData)
    case number(Double)
    case text(String)
    case contact(ContactData)
    
    enum CodingKeys: String, CodingKey {
        case type, event, task, number, text, contact
    }
    
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .event(let event):
            try container.encode("event", forKey: .type)
            try container.encode(event, forKey: .event)
        case .task(let task):
            try container.encode("task", forKey: .type)
            try container.encode(task, forKey: .task)
        case .number(let number):
            try container.encode("number", forKey: .type)
            try container.encode(number, forKey: .number)
        case .text(let text):
            try container.encode("text", forKey: .type)
            try container.encode(text, forKey: .text)
        case .contact(let contact):
            try container.encode("contact", forKey: .type)
            try container.encode(contact, forKey: .contact)
        }
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let type = try container.decode(String.self, forKey: .type)
        switch type {
        case "event":
            let event = try container.decode(EventData.self, forKey: .event)
            self = .event(event)
        case "task":
            let task = try container.decode(TaskData.self, forKey: .task)
            self = .task(task)
        case "number":
            let number = try container.decode(Double.self, forKey: .number)
            self = .number(number)
        case "text":
            let text = try container.decode(String.self, forKey: .text)
            self = .text(text)
        case "contact":
            let contact = try container.decode(ContactData.self, forKey: .contact)
            self = .contact(contact)
        default:
            throw DecodingError.dataCorruptedError(forKey: .type, in: container, debugDescription: "Unknown DataValue type")
        }
    }
}

struct EventData: Codable {
    let id: String
    let title: String
    let startDate: Date
    let endDate: Date
    let calendarName: String
    let calendarColor: String
    let location: String?
    let notes: String?
    let isAllDay: Bool
    let source: DataSourceType
    let sourceIdentifier: String
}

struct TaskData: Codable {
    let id: String
    let title: String
    let isCompleted: Bool
    let dueDate: Date?
    let priority: String
    let notes: String?
    let source: DataSourceType
    let sourceIdentifier: String
}

struct ContactData: Codable {
    let id: String
    let name: String
    let email: String?
    let phone: String?
    let imageData: Data?
}

enum DataSourceType: String, Codable {
    case appleCalendar
    case appleReminders
    case appleHealth
    case appleContacts
    case applePhotos
}

// MARK: - Errors

enum IntegrationError: Error {
    case notAuthorized
    case fetchFailed
    
    var localizedDescription: String {
        switch self {
        case .notAuthorized:
            return "Permission not granted. Please enable access in Settings."
        case .fetchFailed:
            return "Failed to fetch data from integration."
        }
    }
}
