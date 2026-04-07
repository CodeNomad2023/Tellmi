//
//  BYOLSuccessView.swift
//  Tellmi
//
//  Created by Merlin on 2026-04-05.
//  Success screen after BYOL connection
//

import SwiftUI

struct BYOLSuccessView: View {
    @Environment(\.dismiss) private var dismiss
    let provider: BYOLProvider
    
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
                Text("Connected!")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                
                Text("Successfully connected to \(provider.rawValue)")
                    .font(.title3)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal)
            
            // Provider info
            VStack(spacing: 16) {
                InfoRow(
                    icon: "dollarsign.circle.fill",
                    title: "Estimated Cost",
                    value: provider.estimatedMonthlyCost
                )
                
                InfoRow(
                    icon: "infinity.circle.fill",
                    title: "Request Limit",
                    value: "Unlimited"
                )
                
                InfoRow(
                    icon: "lock.shield.fill",
                    title: "Security",
                    value: "Stored in iOS Keychain"
                )
            }
            .padding()
            .background(Color(.systemGray6))
            .cornerRadius(16)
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

struct InfoRow: View {
    let icon: String
    let title: String
    let value: String
    
    var body: some View {
        HStack {
            Image(systemName: icon)
                .font(.title2)
                .foregroundColor(.blue)
                .frame(width: 40)
            
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                Text(value)
                    .font(.body)
                    .fontWeight(.medium)
            }
            
            Spacer()
        }
        .padding(.horizontal)
    }
}

struct BYOLSuccessView_Previews: PreviewProvider {
    static var previews: some View {
        BYOLSuccessView(provider: .openRouter)
    }
}
