//
//  FreeTierSuccessView.swift
//  Tellmi
//
//  Created by Merlin on 2026-04-05.
//  Success screen after selecting free tier
//

import SwiftUI

struct FreeTierSuccessView: View {
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        VStack(spacing: 32) {
            Spacer()
            
            // Success Icon
            ZStack {
                Circle()
                    .fill(Color.green.opacity(0.2))
                    .frame(width: 120, height: 120)
                
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 80))
                    .foregroundColor(.green)
            }
            
            // Header
            VStack(spacing: 12) {
                Text("You're All Set!")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                
                Text("You get 50 free AI requests this month.")
                    .font(.title3)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal)
            
            // What you can do
            VStack(alignment: .leading, spacing: 16) {
                Text("That's enough to:")
                    .font(.headline)
                    .padding(.horizontal)
                
                FeatureRow(icon: "square.grid.2x2", text: "Create 10-15 panels")
                FeatureRow(icon: "paintbrush", text: "Customize your workspace")
                FeatureRow(icon: "sparkles", text: "Experience the magic")
            }
            .padding()
            .background(Color(.systemGray6))
            .cornerRadius(16)
            .padding(.horizontal)
            
            // Upgrade options
            VStack(alignment: .leading, spacing: 12) {
                Text("After 50 requests, you can:")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .padding(.horizontal)
                
                UpgradeOption(icon: "infinity", text: "Upgrade to unlimited ($9/mo)")
                UpgradeOption(icon: "key", text: "Connect your own API key")
                UpgradeOption(icon: "calendar", text: "Wait for next month's reset")
            }
            .padding(.horizontal)
            
            Spacer()
            
            // Continue button
            Button(action: { dismiss() }) {
                Text("Start Using Tellmi")
                    .font(.headline)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.blue)
                    .cornerRadius(12)
            }
            .padding(.horizontal)
            .padding(.bottom, 32)
        }
    }
}

struct FeatureRow: View {
    let icon: String
    let text: String
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundColor(.blue)
                .frame(width: 24)
            
            Text(text)
                .font(.body)
        }
        .padding(.horizontal)
    }
}

struct UpgradeOption: View {
    let icon: String
    let text: String
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.caption)
                .foregroundColor(.secondary)
                .frame(width: 16)
            
            Text(text)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding(.horizontal)
    }
}

struct FreeTierSuccessView_Previews: PreviewProvider {
    static var previews: some View {
        FreeTierSuccessView()
    }
}
