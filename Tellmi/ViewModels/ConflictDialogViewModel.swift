//
//  ConflictDialogViewModel.swift
//  Tellmi
//
//  Created by AI Assistant on 3/25/26.
//

import Foundation
import SwiftUI
import Combine
import UIKit

@MainActor
class ConflictDialogViewModel: ObservableObject {
    @Published var proposedTitle: String = ""
    @Published var proposedStart: Date = Date()
    @Published var proposedEnd: Date = Date()
    @Published var conflicts: [EventData] = []
    @Published var isPresented: Bool = false
    
    // Callback for user actions
    var onAddAnyway: (() -> Void)?
    var onCancel: (() -> Void)?
    
    func show(
        title: String,
        start: Date,
        end: Date,
        conflicts: [EventData],
        onAddAnyway: @escaping () -> Void,
        onCancel: @escaping () -> Void
    ) {
        print("🔍 ViewModel show() called - title=\(title), start=\(start), end=\(end), conflicts=\(conflicts.count)")
        
        // Warning haptic for conflict alert
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.warning)
        
        self.proposedTitle = title
        self.proposedStart = start
        self.proposedEnd = end
        self.conflicts = conflicts
        self.onAddAnyway = onAddAnyway
        self.onCancel = onCancel
        self.isPresented = true
        print("🔍 ViewModel state set - isPresented=\(isPresented)")
    }
    
    func handleAddAnyway() {
        print("🔍 ViewModel handleAddAnyway() called")
        isPresented = false
        onAddAnyway?()
    }
    
    func handleCancel() {
        print("🔍 ViewModel handleCancel() called")
        isPresented = false
        onCancel?()
    }
}
