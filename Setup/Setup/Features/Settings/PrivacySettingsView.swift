//
//  PrivacySettingsView.swift
//  setup
//
//  What leaves the device, and what doesn't.
//
//  Written as plain statements about how the code actually behaves, not as a
//  policy. Everything claimed here is enforced somewhere specific: serial numbers
//  are absent from `GearSnapshot`, price inclusion is decided in
//  `AIContextBuilder`, and keys live in `AICredentialStore`.
//

import SwiftUI

struct PrivacySettingsView: View {

    var body: some View {
        Form {
            Section {
                PrivacyPoint(
                    symbolName: "iphone",
                    title: "Your setup stays on this device",
                    detail: "The inventory is stored locally. There is no account, no server, and nothing syncs anywhere."
                )
                PrivacyPoint(
                    symbolName: "wifi.slash",
                    title: "It works offline",
                    detail: "Every assessment on the Home and detail screens is worked out on this device. Only the AI features need a connection."
                )
            } header: {
                Text("Local")
            }

            Section {
                PrivacyPoint(
                    symbolName: "scissors",
                    title: "Only the relevant part is sent",
                    detail: "When you ask a question, setup picks the items relevant to it rather than sending your whole inventory."
                )
                PrivacyPoint(
                    symbolName: "number",
                    title: "Serial numbers are never sent",
                    detail: "They're excluded by design, not by a filter that could be forgotten."
                )
                PrivacyPoint(
                    symbolName: "sterlingsign.circle",
                    title: "Prices are sent only when relevant",
                    detail: "If your question isn't about cost or value, what you paid isn't included."
                )
                PrivacyPoint(
                    symbolName: "key",
                    title: "Your API key stays in the keychain",
                    detail: "It's stored on this device only, isn't included in backups, and doesn't sync."
                )
            } header: {
                Text("When you use AI")
            } footer: {
                Text("Requests go directly from this device to the provider whose key you entered. setup has no server in between.")
            }

            Section {
                PrivacyPoint(
                    symbolName: "square.and.arrow.up",
                    title: "Sharing an item leaves things out",
                    detail: "Shared text includes the name, brand and connectors — not the price, the location, or the serial number."
                )
            } header: {
                Text("Sharing")
            }
        }
        .navigationTitle("Privacy")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct PrivacyPoint: View {
    let symbolName: String
    let title: String
    let detail: String

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } icon: {
            Image(systemName: symbolName)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    NavigationStack { PrivacySettingsView() }
}
