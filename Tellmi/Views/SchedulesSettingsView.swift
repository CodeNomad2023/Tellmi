//
//  SchedulesSettingsView.swift
//  Tellmi
//
//  View and manage scheduled content
//

import SwiftUI

struct SchedulesSettingsView: View {
    @State private var tasks: [ScheduledContentTask] = []
    
    var body: some View {
        List {
            if tasks.isEmpty {
                Section {
                    VStack(spacing: 12) {
                        Image(systemName: "calendar.badge.clock")
                            .font(.system(size: 48))
                            .foregroundColor(.gray)
                        
                        Text("No Schedules")
                            .font(.headline)
                        
                        Text("Create schedules by saying:\n\"Send me a quote every day at 7am\"")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 40)
                }
            } else {
                ForEach(tasks) { task in
                    ScheduleRow(task: task, onToggle: {
                        toggleTask(task)
                    }, onDelete: {
                        deleteTask(task)
                    })
                }
            }
        }
        .navigationTitle("Schedules")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            loadTasks()
        }
        .refreshable {
            loadTasks()
        }
    }
    
    private func loadTasks() {
        tasks = AppConfigEngine.shared.scheduledTasks()
    }
    
    private func toggleTask(_ task: ScheduledContentTask) {
        // TODO: Add toggle method to AppConfigEngine
        print("Toggle task: \(task.id)")
        loadTasks()
    }
    
    private func deleteTask(_ task: ScheduledContentTask) {
        // TODO: Add delete method to AppConfigEngine
        print("Delete task: \(task.id)")
        loadTasks()
    }
}

struct ScheduleRow: View {
    let task: ScheduledContentTask
    let onToggle: () -> Void
    let onDelete: () -> Void
    
    var body: some View {
        HStack(spacing: 12) {
            // Type icon
            Image(systemName: iconName)
                .font(.system(size: 20))
                .foregroundColor(iconColor)
                .frame(width: 32)
            
            VStack(alignment: .leading, spacing: 4) {
                Text(task.userPrompt)
                    .font(.system(size: 16, weight: .medium))
                    .lineLimit(2)
                
                HStack(spacing: 4) {
                    Text(frequencyText)
                        .font(.system(size: 14))
                        .foregroundColor(.secondary)
                    
                    Text("•")
                        .foregroundColor(.secondary)
                    
                    Text(timeText)
                        .font(.system(size: 14))
                        .foregroundColor(.secondary)
                }
                
                if let lastExecuted = task.lastExecutedAt {
                    Text("Last: \(formatRelativeTime(lastExecuted))")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary.opacity(0.6))
                }
            }
            
            Spacer()
            
            Toggle("", isOn: .constant(task.isActive))
                .labelsHidden()
                .onChange(of: task.isActive) { _ in
                    onToggle()
                }
        }
        .padding(.vertical, 4)
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button(role: .destructive) {
                onDelete()
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
    }
    
    private var iconName: String {
        switch task.contentType {
        case .quote: return "quote.bubble.fill"
        case .mealPlan: return "fork.knife"
        case .summary: return "doc.text.fill"
        case .weatherBrief: return "cloud.sun.fill"
        case .custom: return "calendar.badge.clock"
        }
    }
    
    private var iconColor: Color {
        switch task.contentType {
        case .quote: return .blue
        case .mealPlan: return .green
        case .summary: return .orange
        case .weatherBrief: return .cyan
        case .custom: return .purple
        }
    }
    
    private var frequencyText: String {
        switch task.schedule.frequency {
        case .daily:
            return "Daily"
        case .weekly:
            if let days = task.schedule.daysOfWeek, !days.isEmpty {
                let dayNames = days.map { dayName(for: $0) }.joined(separator: ", ")
                return dayNames
            }
            return "Weekly"
        }
    }
    
    private var timeText: String {
        let hour = task.schedule.time.hour
        let minute = task.schedule.time.minute
        let hour12 = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour)
        let ampm = hour < 12 ? "AM" : "PM"
        
        if minute == 0 {
            return "\(hour12) \(ampm)"
        } else {
            return String(format: "%d:%02d %@", hour12, minute, ampm)
        }
    }
    
    private func dayName(for day: Int) -> String {
        switch day {
        case 1: return "Sun"
        case 2: return "Mon"
        case 3: return "Tue"
        case 4: return "Wed"
        case 5: return "Thu"
        case 6: return "Fri"
        case 7: return "Sat"
        default: return ""
        }
    }
    
    private func formatRelativeTime(_ date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .short
        return formatter.localizedString(for: date, relativeTo: Date())
    }
}

#Preview {
    NavigationView {
        SchedulesSettingsView()
    }
}
