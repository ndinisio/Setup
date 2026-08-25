//
//  AIStateViews.swift
//  setup
//
//  What the AI features look like when they are thinking, when they have failed,
//  and when they aren't set up.
//
//  The rules these follow: never block the screen, never fake progress, never show
//  a status code, and always offer the next step. The inventory underneath stays
//  fully usable throughout — an AI failure is a missing paragraph, not a broken app.
//

import SwiftUI

/// Shown while a request is in flight. A native indicator and an honest label:
/// the app has no stages to report, so it doesn't invent a progress bar.
struct AIThinkingView: View {
    var label: String = String(localized: "Thinking about your setup…")

    var body: some View {
        HStack(spacing: 10) {
            ProgressView()
            Text(label)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(label))
    }
}

/// Shown when a request failed. Calm, specific, and always with a way forward.
struct AIErrorView: View {
    let error: AIError
    var retry: (() -> Void)?
    var openSettings: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label {
                Text(error.userMessage)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: symbolName)
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 16) {
                if needsSettings, let openSettings {
                    Button("Open Settings", action: openSettings)
                } else if let retry {
                    Button("Try Again", action: retry)
                }
            }
            .font(.subheadline)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var needsSettings: Bool {
        switch error {
        case .notConfigured, .authenticationFailed: true
        default: false
        }
    }

    private var symbolName: String {
        switch error {
        case .offline: "wifi.slash"
        case .notConfigured, .authenticationFailed: "key"
        case .rateLimited: "clock"
        default: "exclamationmark.triangle"
        }
    }
}

/// Shown where an AI feature would be, when no provider has been set up. It
/// explains what would be there rather than pretending the feature is broken.
struct AIUnconfiguredView: View {
    var message: String
    var openSettings: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Button("Set Up AI", action: openSettings)
                .font(.subheadline)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The line that goes under every AI-written paragraph in the app. Small, quiet,
/// and never omitted — a person should always be able to tell which sentences
/// setup calculated and which a model wrote.
struct AIAttributionFooter: View {
    var confidence: AIConfidence?

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            if let confidence {
                Text("Confidence: \(confidence.displayName). \(confidence.detail)")
            }
            Text("Written by AI from what you've recorded. It has no current pricing or availability data.")
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .fixedSize(horizontal: false, vertical: true)
    }
}

#Preview {
    List {
        Section { AIThinkingView() }
        Section { AIErrorView(error: .offline, retry: {}) }
        Section { AIErrorView(error: .notConfigured(.claude), openSettings: {}) }
        Section { AIUnconfiguredView(message: "Add an API key to get insights about this device.", openSettings: {}) }
        Section { AIAttributionFooter(confidence: .medium) }
    }
}
