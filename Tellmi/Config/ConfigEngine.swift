//
//  ConfigEngine.swift
//  Tellmi
//
//  DEPRECATED: Widget system removed. Use PanelRegistry + TabManager instead.
//  Keeping minimal structure for customization logging (will be moved to new system).
//

import Foundation
import Combine
import SwiftUI

class ConfigEngine: ObservableObject {
    static let shared = ConfigEngine()

    @Published var customizationLog: [CustomizationAction] = []

    private let userDefaults = UserDefaults.standard
    private let customizationLogKey = "tellmi_customization_log"

    init() {
        loadCustomizationLog()
    }

    // MARK: - Customization Logging (Preserved)

    func logCustomization(type: String, details: String) {
        let action = CustomizationAction(
            id: UUID(),
            timestamp: Date(),
            type: type,
            details: details
        )

        customizationLog.append(action)
        saveCustomizationLog()
    }

    // MARK: - Persistence

    private func saveCustomizationLog() {
        do {
            let data = try JSONEncoder().encode(customizationLog)
            userDefaults.set(data, forKey: customizationLogKey)
        } catch {
            print("Failed to save customization log: \(error)")
        }
    }

    private func loadCustomizationLog() {
        guard let data = userDefaults.data(forKey: customizationLogKey) else { return }

        do {
            customizationLog = try JSONDecoder().decode([CustomizationAction].self, from: data)
        } catch {
            print("Failed to load customization log: \(error)")
        }
    }
}

// MARK: - Customization Action

struct CustomizationAction: Codable, Identifiable {
    let id: UUID
    let timestamp: Date
    let type: String
    let details: String
}

// MARK: - REMOVED (Widget System Deleted)
//
// The following have been removed:
// - WidgetConfig struct
// - WidgetState struct
// - Widget management methods
// - Widget persistence
//
// Migration to unified AppletPanel system complete.
// See: PanelRegistry.swift, TabManager.swift
