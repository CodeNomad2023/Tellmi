//
//  FirstLaunchView.swift
//  Tellmi
//
//  Splash screen shown on first launch.
//

import SwiftUI

struct FirstLaunchView: View {
    @Binding var showingSplash: Bool
    
    var body: some View {
        VStack(spacing: 32) {
            Spacer()
            
            // Logo
            Image(systemName: "sparkles")
                .font(.system(size: 80))
                .foregroundColor(.blue)
                .symbolEffect(.pulse)
            
            // Title
            Text("Tellmi")
                .font(.largeTitle)
                .fontWeight(.bold)
            
            // Tagline
            Text("Your app, your way.")
                .font(.title3)
                .foregroundColor(.secondary)
            
            Spacer()
            
            // Suggestions
            VStack(alignment: .leading, spacing: 16) {
                Text("Try asking:")
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                SuggestionRow(icon: "drop.fill", text: "Track my water intake")
                SuggestionRow(icon: "calendar", text: "Show my calendar")
                SuggestionRow(icon: "cup.and.saucer.fill", text: "Track my coffee")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
            .background(Color(.secondarySystemBackground))
            .cornerRadius(16)
            .padding(.horizontal)
            
            Spacer()
            
            // Start button
            Button(action: {
                createHomeTab()
                showingSplash = false
            }) {
                Text("Start Building")
                    .font(.headline)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.blue)
                    .cornerRadius(16)
            }
            .padding(.horizontal)
            .padding(.bottom, 32)
        }
        .padding()
    }
    
    private func createHomeTab() {
        let homeTab = TabManager.shared.createTab(name: "Home", icon: "house.fill")
        TabManager.shared.activeTabId = homeTab.id
        TabManager.shared.saveActiveTab()
        
        print("🏠 Created Home tab on first launch")
    }
}

struct SuggestionRow: View {
    let icon: String
    let text: String
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundColor(.blue)
                .frame(width: 24)
            
            Text(text)
                .font(.subheadline)
        }
    }
}

#Preview {
    FirstLaunchView(showingSplash: .constant(true))
}
