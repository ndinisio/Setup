//
//  AppDependencies.swift
//  setup
//
//  Services are handed to the interface rather than reached for.
//
//  There is no `AIService.shared`. Views read one dependency container from the
//  environment, which means a preview or a test can hand them a container whose
//  AI never touches the network, and nothing in the view has to know.
//

import SwiftUI

@MainActor
@Observable
final class AppDependencies {

    let credentials: AICredentialStoring
    let ai: AIService
    let notifications: NotificationScheduler

    init(
        credentials: AICredentialStoring,
        ai: AIService,
        notifications: NotificationScheduler
    ) {
        self.credentials = credentials
        self.ai = ai
        self.notifications = notifications
    }

    /// The real thing: keychain-backed credentials, Claude first, Groq behind it.
    static func live() -> AppDependencies {
        let credentials = KeychainCredentialStore()
        return AppDependencies(
            credentials: credentials,
            ai: AIService(credentials: credentials),
            notifications: NotificationScheduler()
        )
    }

    /// For previews and tests. No keys, so `isConfigured` is false and every screen
    /// renders its unconfigured state — which is exactly the state worth checking.
    static func preview() -> AppDependencies {
        let credentials = InMemoryCredentialStore()
        return AppDependencies(
            credentials: credentials,
            ai: AIService(credentials: credentials),
            notifications: NotificationScheduler()
        )
    }

    /// Rebuilds the providers after a model choice changes in settings.
    func reloadProviders(claudeModel: String, groqModel: String) {
        ai.updateProviders([
            ClaudeProvider(credentials: credentials, model: claudeModel),
            GroqProvider(credentials: credentials, model: groqModel)
        ])
    }
}

// MARK: - Preferences

/// Keys for the handful of user preferences the app keeps. Gathered here so the
/// same string is never typed twice across the interface.
enum PreferenceKey {
    static let appearance = "appearance"
    static let hasCompletedWelcome = "hasCompletedWelcome"
    static let warrantyReminders = "notifications.warranty"
    static let replacementReminders = "notifications.replacement"
    static let claudeModel = "ai.claudeModel"
    static let groqModel = "ai.groqModel"
    static let inventoryLayout = "inventory.layout"
}

enum AppAppearance: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .system: String(localized: "System")
        case .light: String(localized: "Light")
        case .dark: String(localized: "Dark")
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}
