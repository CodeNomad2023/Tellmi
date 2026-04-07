//
//  MicrosoftAuthService.swift
//  Tellmi
//
//  Multi-account Microsoft OAuth service for MVP.
//  Uses ASWebAuthenticationSession + PKCE.
//

import Foundation
import Combine
import AuthenticationServices
import UIKit
import CryptoKit

struct MicrosoftAccount: Codable, Identifiable, Hashable {
    let id: String
    var displayName: String
    var createdAt: Date
}

final class MicrosoftAuthService: NSObject, ObservableObject {
    static let shared = MicrosoftAuthService()

    @Published private(set) var isAuthenticated: Bool = false
    @Published private(set) var isAuthenticating: Bool = false
    @Published private(set) var accounts: [MicrosoftAccount] = []

    private let clientId = "e39fe093-7b8a-47e2-9e16-eba2c171b2a0"
    private let tenant = "common"
    private let redirectURI = "msauth.com.tellmi.app://auth"
    private let callbackScheme = "msauth.com.tellmi.app"

    private let accountsKey = "microsoft_accounts"
    private let selectedAccountIdKey = "microsoft_selected_account_id"
    private let userDefaults = UserDefaults.standard

    private var webAuthSession: ASWebAuthenticationSession?
    private var currentCodeVerifier: String?
    private var pendingAccountId: String?
    private var pendingDisplayName: String?

    override init() {
        super.init()
        loadAccounts()
        isAuthenticated = hasValidAccessToken
    }

    // MARK: - Account Management

    var selectedAccountId: String? {
        get { userDefaults.string(forKey: selectedAccountIdKey) }
        set { userDefaults.set(newValue, forKey: selectedAccountIdKey) }
    }

    var hasValidAccessToken: Bool {
        hasValidAccessToken(for: selectedAccountId)
    }

    func hasValidAccessToken(for accountId: String?) -> Bool {
        guard let accountId else { return false }
        guard let token = KeychainHelper.get(tokenKey(for: accountId)), !token.isEmpty else { return false }

        if let expiry = userDefaults.object(forKey: expiryKey(for: accountId)) as? Date {
            return Date() < expiry
        }
        return true
    }

    func getAccessToken(for accountId: String? = nil) -> String? {
        let resolved = accountId ?? selectedAccountId
        guard let resolved, hasValidAccessToken(for: resolved) else { return nil }
        return KeychainHelper.get(tokenKey(for: resolved))
    }

    @discardableResult
    func signInNewAccount(displayName: String? = nil) async throws -> MicrosoftAccount {
        let accountId = UUID().uuidString
        return try await signIn(accountId: accountId, displayName: displayName, createIfMissing: true)
    }

    @discardableResult
    func signIn(accountId: String, displayName: String? = nil, createIfMissing: Bool = false) async throws -> MicrosoftAccount {
        let fallbackName = displayName?.trimmingCharacters(in: .whitespacesAndNewlines)
        pendingAccountId = accountId
        pendingDisplayName = (fallbackName?.isEmpty == false) ? fallbackName : nil
        var didComplete = false
        defer {
            if !didComplete {
                pendingAccountId = nil
                pendingDisplayName = nil
            }
        }

        try await signInFlow()

        if let idx = accounts.firstIndex(where: { $0.id == accountId }) {
            if let name = pendingDisplayName, !name.isEmpty {
                accounts[idx].displayName = name
            }
            saveAccounts()
            selectedAccountId = accountId
            pendingAccountId = nil
            pendingDisplayName = nil
            isAuthenticated = hasValidAccessToken
            didComplete = true
            return accounts[idx]
        }

        guard createIfMissing || displayName != nil else {
            // Existing account was expected but not found; create fallback account record.
            let created = MicrosoftAccount(id: accountId, displayName: pendingDisplayName ?? "Microsoft \(accounts.count + 1)", createdAt: Date())
            accounts.append(created)
            saveAccounts()
            selectedAccountId = accountId
            pendingAccountId = nil
            pendingDisplayName = nil
            isAuthenticated = hasValidAccessToken
            didComplete = true
            return created
        }

        let account = MicrosoftAccount(
            id: accountId,
            displayName: pendingDisplayName ?? "Microsoft \(accounts.count + 1)",
            createdAt: Date()
        )

        accounts.append(account)
        saveAccounts()
        selectedAccountId = account.id

        pendingAccountId = nil
        pendingDisplayName = nil
        isAuthenticated = hasValidAccessToken
        didComplete = true

        return account
    }

    func setSelectedAccount(_ accountId: String) {
        selectedAccountId = accountId
        isAuthenticated = hasValidAccessToken
    }

    func renameAccount(_ accountId: String, to newName: String) {
        let cleaned = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty, let index = accounts.firstIndex(where: { $0.id == accountId }) else { return }
        
        print("🔄 Renaming account \(accountId) to '\(cleaned)'")
        accounts[index].displayName = cleaned
        saveAccounts()
        
        // Update all panels using this account
        Task { @MainActor in
            let registry = PanelRegistry.shared
            print("🔍 Checking \(registry.panels.count) panels for accountId: \(accountId)")
            
            for (panelId, panel) in registry.panels where panel.config.accountId == accountId {
                print("✏️ Updating panel \(panel.config.title) (accountId: \(panel.config.accountId ?? "nil"))")
                var updatedConfig = panel.config
                updatedConfig.accountName = cleaned
                registry.update(panelId: panelId, config: updatedConfig)
                print("   → New accountName: \(updatedConfig.accountName ?? "nil")")
            }
        }
    }

    func signOut(accountId: String? = nil) {
        let resolved = accountId ?? selectedAccountId
        guard let resolved else { return }

        KeychainHelper.remove(tokenKey(for: resolved))
        userDefaults.removeObject(forKey: expiryKey(for: resolved))

        if let index = accounts.firstIndex(where: { $0.id == resolved }) {
            accounts.remove(at: index)
            saveAccounts()
        }

        if selectedAccountId == resolved {
            selectedAccountId = accounts.first?.id
        }

        isAuthenticated = hasValidAccessToken
    }

    // Backward compatibility
    func signIn() async throws {
        _ = try await signInNewAccount()
    }

    // MARK: - OAuth

    private func signInFlow() async throws {
        if isAuthenticating { return }
        isAuthenticating = true
        defer { isAuthenticating = false }

        let scope = [
            "openid", "profile", "offline_access", "User.Read",
            "Mail.Read", "Mail.ReadWrite", "Mail.Send", 
            "Files.Read", "Files.ReadWrite",
            "Calendars.Read", "Calendars.ReadWrite",
            "Tasks.Read", "Tasks.ReadWrite"
        ].joined(separator: " ")

        guard let encodedRedirect = redirectURI.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let encodedScope = scope.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let encodedClientId = clientId.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) else {
            throw MicrosoftAuthError.invalidAuthURL
        }

        let state = UUID().uuidString
        let codeVerifier = Self.generateCodeVerifier()
        let codeChallenge = Self.codeChallenge(from: codeVerifier)
        currentCodeVerifier = codeVerifier

        guard let encodedCodeChallenge = codeChallenge.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) else {
            throw MicrosoftAuthError.invalidAuthURL
        }

        let authURLString = "https://login.microsoftonline.com/\(tenant)/oauth2/v2.0/authorize?client_id=\(encodedClientId)&response_type=code&redirect_uri=\(encodedRedirect)&response_mode=query&scope=\(encodedScope)&state=\(state)&code_challenge=\(encodedCodeChallenge)&code_challenge_method=S256&prompt=select_account"

        guard let authURL = URL(string: authURLString) else { throw MicrosoftAuthError.invalidAuthURL }

        let callbackURL = try await runWebAuthSession(url: authURL)
        try await handleAuthCallback(callbackURL)
    }

    private func runWebAuthSession(url: URL) async throws -> URL {
        try await withCheckedThrowingContinuation { continuation in
            let session = ASWebAuthenticationSession(url: url, callbackURLScheme: callbackScheme) { callbackURL, error in
                if let error {
                    if let authError = error as? ASWebAuthenticationSessionError,
                       authError.code == .canceledLogin {
                        continuation.resume(throwing: MicrosoftAuthError.sessionCancelled)
                    } else {
                        continuation.resume(throwing: error)
                    }
                    return
                }
                guard let callbackURL else {
                    continuation.resume(throwing: MicrosoftAuthError.callbackMissing)
                    return
                }
                continuation.resume(returning: callbackURL)
            }

            session.presentationContextProvider = self
            // Use ephemeral web session to reduce broker/hand-off cancellation edge-cases
            // when adding additional accounts.
            session.prefersEphemeralWebBrowserSession = true
            self.webAuthSession = session

            if !session.start() {
                continuation.resume(throwing: MicrosoftAuthError.sessionStartFailed)
            }
        }
    }

    private func handleAuthCallback(_ callbackURL: URL) async throws {
        guard let components = URLComponents(url: callbackURL, resolvingAgainstBaseURL: false),
              let queryItems = components.queryItems else {
            throw MicrosoftAuthError.callbackMissing
        }

        let values = queryItems.reduce(into: [String: String]()) { result, item in
            result[item.name] = item.value
        }

        if let error = values["error"] {
            let description = values["error_description"] ?? "Unknown Microsoft auth error"
            throw MicrosoftAuthError.providerError("\(error): \(description)")
        }

        guard let authCode = values["code"], !authCode.isEmpty else {
            throw MicrosoftAuthError.codeMissing
        }

        try await exchangeCodeForToken(authCode)
    }

    private func exchangeCodeForToken(_ code: String) async throws {
        guard let codeVerifier = currentCodeVerifier else {
            throw MicrosoftAuthError.codeVerifierMissing
        }

        guard let tokenURL = URL(string: "https://login.microsoftonline.com/\(tenant)/oauth2/v2.0/token") else {
            throw MicrosoftAuthError.invalidAuthURL
        }

        var request = URLRequest(url: tokenURL)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")

        let form: [String: String] = [
            "client_id": clientId,
            "grant_type": "authorization_code",
            "code": code,
            "redirect_uri": redirectURI,
            "code_verifier": codeVerifier
        ]

        let body = form
            .map { key, value in
                let encodedKey = key.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? key
                let encodedValue = value.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? value
                return "\(encodedKey)=\(encodedValue)"
            }
            .joined(separator: "&")

        request.httpBody = body.data(using: .utf8)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw MicrosoftAuthError.tokenExchangeFailed("Invalid response")
        }

        guard (200...299).contains(http.statusCode) else {
            let message = String(data: data, encoding: .utf8) ?? "<no body>"
            throw MicrosoftAuthError.tokenExchangeFailed("HTTP \(http.statusCode): \(message)")
        }

        let tokenResponse = try JSONDecoder().decode(TokenResponse.self, from: data)
        guard let accessToken = tokenResponse.accessToken, !accessToken.isEmpty else {
            throw MicrosoftAuthError.tokenMissing
        }

        guard let accountId = pendingAccountId else {
            throw MicrosoftAuthError.accountContextMissing
        }

        KeychainHelper.set(accessToken, forKey: tokenKey(for: accountId))

        if let expiresIn = tokenResponse.expiresIn {
            let expiry = Date().addingTimeInterval(TimeInterval(expiresIn - 60))
            userDefaults.set(expiry, forKey: expiryKey(for: accountId))
        } else {
            userDefaults.removeObject(forKey: expiryKey(for: accountId))
        }

        currentCodeVerifier = nil
        
        // Fetch user profile to check for duplicates
        try await checkForDuplicateAccount(accountId: accountId, token: accessToken)
    }
    
    private func checkForDuplicateAccount(accountId: String, token: String) async throws {
        // Fetch user profile from Microsoft Graph
        guard let url = URL(string: "https://graph.microsoft.com/v1.0/me?$select=mail,userPrincipalName") else { return }
        
        var request = URLRequest(url: url)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        
        let (data, _) = try await URLSession.shared.data(for: request)
        
        struct UserProfile: Codable {
            let mail: String?
            let userPrincipalName: String?
        }
        
        let profile = try JSONDecoder().decode(UserProfile.self, from: data)
        let email = profile.mail ?? profile.userPrincipalName
        
        print("🔍 New account email: \(email ?? "unknown")")
        
        // Check if this email already exists in another account
        for existing in accounts where existing.id != accountId {
            // We'd need to fetch profile for each existing account to compare
            // For now, just log that we got the email
            print("   Existing account: \(existing.displayName)")
        }
        
        // TODO: Store email in MicrosoftAccount model for future duplicate checking
    }

    // MARK: - Storage

    private func tokenKey(for accountId: String) -> String {
        "microsoft_graph_access_token_\(accountId)"
    }

    private func expiryKey(for accountId: String) -> String {
        "microsoft_graph_access_token_expiry_\(accountId)"
    }

    private func loadAccounts() {
        guard let data = userDefaults.data(forKey: accountsKey) else { return }
        do {
            accounts = try JSONDecoder().decode([MicrosoftAccount].self, from: data)
        } catch {
            accounts = []
        }
    }

    private func saveAccounts() {
        do {
            let data = try JSONEncoder().encode(accounts)
            userDefaults.set(data, forKey: accountsKey)
        } catch {
            print("Failed to save microsoft accounts: \(error)")
        }
    }
}

extension MicrosoftAuthService: ASWebAuthenticationPresentationContextProviding {
    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let window = windowScene.windows.first {
            return window
        }
        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene {
            return ASPresentationAnchor(windowScene: windowScene)
        }
        fatalError("No window scene available for ASWebAuthenticationSession presentation anchor")
    }
}

enum MicrosoftAuthError: LocalizedError {
    case invalidAuthURL
    case callbackMissing
    case codeMissing
    case codeVerifierMissing
    case tokenMissing
    case tokenExchangeFailed(String)
    case sessionStartFailed
    case sessionCancelled
    case providerError(String)
    case accountContextMissing

    var errorDescription: String? {
        switch self {
        case .invalidAuthURL:
            return "Failed to build Microsoft sign-in URL."
        case .callbackMissing:
            return "Microsoft sign-in callback was not received."
        case .codeMissing:
            return "Microsoft sign-in completed but no auth code was returned."
        case .codeVerifierMissing:
            return "Missing PKCE code verifier for token exchange."
        case .tokenMissing:
            return "Microsoft sign-in completed but no access token was returned."
        case .tokenExchangeFailed(let message):
            return "Token exchange failed: \(message)"
        case .sessionStartFailed:
            return "Unable to start Microsoft sign-in session."
        case .sessionCancelled:
            return "Microsoft sign-in was cancelled before Tellmi received the callback. Please tap Add Account and complete sign-in in Safari when prompted."
        case .providerError(let message):
            return message
        case .accountContextMissing:
            return "Missing account context while saving token."
        }
    }
}

private struct TokenResponse: Decodable {
    let accessToken: String?
    let expiresIn: Int?

    enum CodingKeys: String, CodingKey {
        case accessToken = "access_token"
        case expiresIn = "expires_in"
    }
}

private extension MicrosoftAuthService {
    static func generateCodeVerifier(length: Int = 64) -> String {
        let charset = Array("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~")
        return String((0..<length).compactMap { _ in charset.randomElement() })
    }

    static func codeChallenge(from verifier: String) -> String {
        let data = Data(verifier.utf8)
        let digest = SHA256.hash(data: data)
        let hashData = Data(digest)
        return hashData.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
