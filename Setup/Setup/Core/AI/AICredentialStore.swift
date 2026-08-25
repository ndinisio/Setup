//
//  AICredentialStore.swift
//  setup
//
//  Where API keys live: the keychain, and nowhere else.
//
//  No key is compiled in, checked in, written to a plist, or placed in the asset
//  catalogue. A key a person enters is stored with `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`,
//  so it doesn't travel in a backup and doesn't sync to their other devices.
//
//  For development builds a key may instead come from the environment — set the
//  variable in the Xcode scheme, which is a local file, not a committed one.
//
//  Note on production: a key shipped inside an app can be extracted from the IPA,
//  whatever it's wrapped in. This design is right for a personal build, where the
//  key belongs to the person typing it. An App Store build should call a backend
//  that holds the credential instead, and `AIProvider` is the seam where that
//  swap happens — a `ProxyProvider` alongside the two here, with nothing above
//  this layer changing.
//

import Foundation
import Security

protocol AICredentialStoring: Sendable {
    func key(for provider: AIProviderID) -> String?
    func setKey(_ key: String?, for provider: AIProviderID) throws
    func hasKey(for provider: AIProviderID) -> Bool
}

struct KeychainCredentialStore: AICredentialStoring {

    enum StoreError: Error {
        case unexpectedStatus(OSStatus)
    }

    private let service: String

    init(service: String = "com.ndinisio.Setup.ai-credentials") {
        self.service = service
    }

    /// Development escape hatch. Checked before the keychain so a scheme variable
    /// always wins on a debug build, and never consulted in release.
    private func environmentKey(for provider: AIProviderID) -> String? {
        #if DEBUG
        let name = switch provider {
        case .claude: "ANTHROPIC_API_KEY"
        case .groq: "GROQ_API_KEY"
        }
        guard let value = ProcessInfo.processInfo.environment[name],
              !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else { return nil }
        return value
        #else
        return nil
        #endif
    }

    func key(for provider: AIProviderID) -> String? {
        if let fromEnvironment = environmentKey(for: provider) { return fromEnvironment }

        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: provider.rawValue,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        query[kSecUseDataProtectionKeychain as String] = true

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess,
              let data = item as? Data,
              let value = String(data: data, encoding: .utf8),
              !value.isEmpty
        else { return nil }
        return value
    }

    func setKey(_ key: String?, for provider: AIProviderID) throws {
        let baseQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: provider.rawValue,
            kSecUseDataProtectionKeychain as String: true
        ]

        // Clearing and replacing both start by removing what's there, so the
        // caller never has to know whether a key already existed.
        let deleteStatus = SecItemDelete(baseQuery as CFDictionary)
        guard deleteStatus == errSecSuccess || deleteStatus == errSecItemNotFound else {
            throw StoreError.unexpectedStatus(deleteStatus)
        }

        let trimmed = key?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !trimmed.isEmpty, let data = trimmed.data(using: .utf8) else { return }

        var attributes = baseQuery
        attributes[kSecValueData as String] = data
        attributes[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly

        let addStatus = SecItemAdd(attributes as CFDictionary, nil)
        guard addStatus == errSecSuccess else {
            throw StoreError.unexpectedStatus(addStatus)
        }
    }

    func hasKey(for provider: AIProviderID) -> Bool {
        key(for: provider) != nil
    }
}

/// Used by tests and previews. Holds nothing, persists nothing.
final class InMemoryCredentialStore: AICredentialStoring, @unchecked Sendable {
    private let lock = NSLock()
    private var storage: [AIProviderID: String] = [:]

    init(seed: [AIProviderID: String] = [:]) {
        self.storage = seed
    }

    func key(for provider: AIProviderID) -> String? {
        lock.lock(); defer { lock.unlock() }
        return storage[provider]
    }

    func setKey(_ key: String?, for provider: AIProviderID) throws {
        lock.lock(); defer { lock.unlock() }
        let trimmed = key?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        storage[provider] = trimmed.isEmpty ? nil : trimmed
    }

    func hasKey(for provider: AIProviderID) -> Bool {
        key(for: provider) != nil
    }
}
