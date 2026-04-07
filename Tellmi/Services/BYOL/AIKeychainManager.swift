//
//  AIKeychainManager.swift
//  Tellmi
//
//  Created by Merlin on 2026-04-05.
//  Secure storage for API keys in iOS Keychain
//

import Foundation
import Security

class AIKeychainManager {
    static let shared = AIKeychainManager()
    
    private let service = "ai.gettellmi.apikeys"
    
    private init() {}
    
    // MARK: - Save API Key
    
    func saveAPIKey(_ key: String, for provider: String) {
        let data = key.data(using: .utf8)!
        
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: provider,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlocked
        ]
        
        // Delete existing key first
        SecItemDelete(query as CFDictionary)
        
        // Add new key
        let status = SecItemAdd(query as CFDictionary, nil)
        
        if status == errSecSuccess {
            print("✅ API key saved securely for \(provider)")
        } else {
            print("❌ Failed to save API key: \(status)")
        }
    }
    
    // MARK: - Get API Key
    
    func getAPIKey(for provider: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: provider,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        
        if status == errSecSuccess,
           let data = result as? Data,
           let key = String(data: data, encoding: .utf8) {
            return key
        }
        
        return nil
    }
    
    // MARK: - Delete API Key
    
    func deleteAPIKey(for provider: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: provider
        ]
        
        let status = SecItemDelete(query as CFDictionary)
        
        if status == errSecSuccess {
            print("✅ API key deleted for \(provider)")
        }
    }
    
    // MARK: - Delete All Keys
    
    func deleteAllAPIKeys() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service
        ]
        
        SecItemDelete(query as CFDictionary)
        print("✅ All API keys deleted")
    }
}
