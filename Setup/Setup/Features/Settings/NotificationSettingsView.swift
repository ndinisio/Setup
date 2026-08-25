//
//  NotificationSettingsView.swift
//  setup
//
//  Two reminders, both off by default.
//
//  Permission is asked for at the moment a switch is turned on, which is the one
//  moment the request makes sense. Asking during onboarding — before anyone knows
//  what the app is for — is how apps get permanently denied.
//

import SwiftUI
import SwiftData
import UserNotifications
import UIKit

struct NotificationSettingsView: View {

    @Query private var gear: [Gear]
    @Environment(AppDependencies.self) private var dependencies

    @AppStorage(PreferenceKey.warrantyReminders) private var warrantyReminders = false
    @AppStorage(PreferenceKey.replacementReminders) private var replacementReminders = false

    @State private var authorizationStatus: UNAuthorizationStatus = .notDetermined

    private var isDenied: Bool {
        authorizationStatus == .denied
    }

    var body: some View {
        Form {
            if isDenied {
                Section {
                    Label {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Notifications are turned off for setup")
                            Text("You can turn them back on in the Settings app.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    } icon: {
                        Image(systemName: "bell.slash")
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)

                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        Link("Open iOS Settings", destination: url)
                    }
                }
            }

            Section {
                Toggle("Warranty ending", isOn: $warrantyReminders)
                    .disabled(isDenied)
            } footer: {
                Text("One reminder a month before a warranty ends, for items where you've recorded the date.")
            }

            Section {
                Toggle("Worth reassessing", isOn: $replacementReminders)
                    .disabled(isDenied)
            } footer: {
                Text("One reminder when an item reaches the age its category is usually reassessed at. Not a prompt to buy anything.")
            }

            Section {
                LabeledContent("Scheduled", value: "\(scheduledCount)")
            } footer: {
                Text("Reminders arrive at 10am. setup never sends anything else.")
            }
        }
        .navigationTitle("Notifications")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            authorizationStatus = await dependencies.notifications.authorizationStatus()
        }
        .onChange(of: warrantyReminders) { _, newValue in
            Task { await handleToggle(turnedOn: newValue, binding: { warrantyReminders = $0 }) }
        }
        .onChange(of: replacementReminders) { _, newValue in
            Task { await handleToggle(turnedOn: newValue, binding: { replacementReminders = $0 }) }
        }
    }

    /// A rough count of what would be scheduled, so the screen isn't silent about
    /// whether the switches are doing anything.
    private var scheduledCount: Int {
        guard warrantyReminders || replacementReminders else { return 0 }
        let now = Date()
        var count = 0
        for item in gear.map(\.snapshot) {
            if warrantyReminders, let expiry = item.warrantyExpiry, expiry > now { count += 1 }
            if replacementReminders,
               let purchase = item.purchaseDate,
               let due = Calendar.current.date(byAdding: .month, value: item.effectiveServiceLifeMonths, to: purchase),
               due > now {
                count += 1
            }
        }
        return count
    }

    private func handleToggle(turnedOn: Bool, binding: @escaping (Bool) -> Void) async {
        if turnedOn {
            let granted = await dependencies.notifications.requestAuthorization()
            authorizationStatus = await dependencies.notifications.authorizationStatus()
            guard granted else {
                // Permission was declined, so the switch goes back to reflecting
                // reality rather than staying on and doing nothing.
                binding(false)
                return
            }
        }
        await dependencies.notifications.refresh(
            for: gear.map(\.snapshot),
            warrantyEnabled: warrantyReminders,
            replacementEnabled: replacementReminders
        )
    }
}

#Preview {
    NavigationStack { NotificationSettingsView() }
        .modelContainer(PreviewData.container)
        .environment(AppDependencies.preview())
}
