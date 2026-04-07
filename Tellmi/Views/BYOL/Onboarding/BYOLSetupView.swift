//
//  BYOLSetupView.swift
//  Tellmi
//
//  Created by Merlin on 2026-04-05.
//  BYOL provider setup with escape hatch to free tier
//

import SwiftUI

struct BYOLSetupView: View {
    @StateObject private var providerManager = AIProviderManager.shared
    @Environment(\.dismiss) private var dismiss
    
    let provider: BYOLProvider
    let onFallbackToFree: () -> Void
    
    @State private var apiKey = ""
    @State private var connectionError: String?
    @State private var showingSuccess = false
    
    var body: some View {
        NavigationView {
            VStack(spacing: 24) {
                // Header
                VStack(spacing: 12) {
                    Image(systemName: iconForProvider)
                        .font(.system(size: 60))
                        .foregroundColor(.blue)
                    
                    Text("Connect \(provider.rawValue)")
                        .font(.title)
                        .fontWeight(.bold)
                }
                .padding(.top, 40)
                
                // Instructions
                VStack(alignment: .leading, spacing: 12) {
                    Text("Setup Instructions")
                        .font(.headline)
                    
                    Text(provider.setupInstructions)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    
                    // Open provider website button
                    Button(action: openProviderWebsite) {
                        HStack {
                            Text("Open \(provider.rawValue)")
                            Image(systemName: "arrow.up.right.square")
                        }
                        .font(.subheadline)
                        .foregroundColor(.blue)
                    }
                }
                .padding()
                .background(Color(.systemGray6))
                .cornerRadius(12)
                .padding(.horizontal)
                
                // API Key Input
                VStack(alignment: .leading, spacing: 8) {
                    Text("Paste Your API Key")
                        .font(.headline)
                        .padding(.horizontal)
                    
                    TextField("sk-...", text: $apiKey)
                        .textFieldStyle(RoundedBorderTextFieldStyle())
                        .autocapitalization(.none)
                        .autocorrectionDisabled()
                        .font(.system(.body, design: .monospaced))
                        .padding(.horizontal)
                    
                    if !apiKey.isEmpty && !apiKey.hasPrefix(provider.keyPrefix) {
                        HStack(spacing: 4) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundColor(.orange)
                            Text("Key should start with '\(provider.keyPrefix)'")
                                .font(.caption)
                                .foregroundColor(.orange)
                        }
                        .padding(.horizontal)
                    }
                }
                
                // Test Connection Button
                Button(action: testConnection) {
                    HStack {
                        if providerManager.isTestingConnection {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle(tint: .white))
                            Text("Testing...")
                        } else {
                            Text("Test Connection")
                        }
                    }
                    .font(.headline)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(apiKey.isEmpty ? Color.gray : Color.blue)
                    .cornerRadius(12)
                }
                .disabled(apiKey.isEmpty || providerManager.isTestingConnection)
                .padding(.horizontal)
                
                // Connection Error
                if let error = connectionError {
                    ErrorView(
                        error: error,
                        onTryAgain: { connectionError = nil },
                        onUseFree: handleFallbackToFree
                    )
                    .padding(.horizontal)
                }
                
                Spacer()
                
                // Escape Hatch
                Divider()
                
                Button(action: handleFallbackToFree) {
                    VStack(spacing: 8) {
                        Text("Having trouble?")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        
                        Text("Use Free Tier Instead")
                            .font(.headline)
                            .foregroundColor(.blue)
                    }
                }
                .padding(.bottom, 32)
            }
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarItems(trailing: Button("Cancel") { dismiss() })
        }
        .sheet(isPresented: $showingSuccess) {
            BYOLSuccessView(provider: provider)
        }
    }
    
    private var iconForProvider: String {
        switch provider {
        case .openRouter: return "network"
        case .openAI: return "brain.head.profile"
        case .anthropic: return "sparkles"
        }
    }
    
    private func openProviderWebsite() {
        UIApplication.shared.open(provider.setupURL)
    }
    
    private func testConnection() {
        connectionError = nil
        
        Task {
            let success = await providerManager.switchToBYOL(
                provider: provider,
                apiKey: apiKey
            )
            
            if success {
                showingSuccess = true
            } else {
                connectionError = """
                Connection failed. This could mean:
                • You don't have an active subscription
                • Your API key is incorrect
                • You copied it wrong
                """
            }
        }
    }
    
    private func handleFallbackToFree() {
        providerManager.switchToFreeTier()
        onFallbackToFree()
    }
}

// MARK: - Error View

struct ErrorView: View {
    let error: String
    let onTryAgain: () -> Void
    let onUseFree: () -> Void
    
    var body: some View {
        VStack(spacing: 16) {
            HStack(spacing: 12) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.title2)
                    .foregroundColor(.orange)
                
                VStack(alignment: .leading, spacing: 4) {
                    Text("Connection Failed")
                        .font(.headline)
                        .foregroundColor(.primary)
                    
                    Text(error)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding()
            .background(Color.orange.opacity(0.1))
            .cornerRadius(12)
            
            HStack(spacing: 12) {
                Button(action: onTryAgain) {
                    Text("Try Again")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.blue)
                        .cornerRadius(10)
                }
                
                Button(action: onUseFree) {
                    Text("Use Free Tier")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.blue)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.blue.opacity(0.1))
                        .cornerRadius(10)
                }
            }
        }
    }
}

// MARK: - Preview

struct BYOLSetupView_Previews: PreviewProvider {
    static var previews: some View {
        BYOLSetupView(provider: .openAI, onFallbackToFree: {})
    }
}
