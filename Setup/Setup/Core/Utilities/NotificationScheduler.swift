//
//  NotificationScheduler.swift
//  setup
//
//  Two kinds of reminder, both off until asked for, both about something that is
//  actually about to happen: a warranty ending, and an item reaching the age its
//  category is usually reassessed at.
//
//  Nothing here nudges anyone to buy anything. A reminder that costs the person
//  attention without telling them something they didn't know is spam, whatever
//  the app calls it.
//

import Foundation
import UserNotifications

@MainActor
final class NotificationScheduler {

    /// iOS keeps at most 64 pending local notifications per app. Staying well
    /// under that means a large inventory can't quietly displace the reminders
    /// that matter most.
    private let maximumPending = 40

    private let center = UNUserNotificationCenter.current()

    enum Category: String {
        case warranty = "setup.warranty"
        case replacement = "setup.replacement"
    }

    // MARK: Authorisation

    /// Asked for at the moment a person turns a reminder on — not during onboarding,
    /// where they'd have no idea what they were agreeing to.
    func requestAuthorization() async -> Bool {
        do {
            return try await center.requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            return false
        }
    }

    func authorizationStatus() async -> UNAuthorizationStatus {
        await center.notificationSettings().authorizationStatus
    }

    // MARK: Scheduling

    /// Replaces every scheduled reminder with a fresh set. Called after the
    /// inventory or the preferences change; cheap, and it can't leave a reminder
    /// behind for something the person deleted.
    func refresh(
        for inventory: [GearSnapshot],
        warrantyEnabled: Bool,
        replacementEnabled: Bool,
        now: Date = Date(),
        calendar: Calendar = .current
    ) async {
        center.removeAllPendingNotificationRequests()
        guard warrantyEnabled || replacementEnabled else { return }
        guard await authorizationStatus() == .authorized else { return }

        var requests: [UNNotificationRequest] = []

        if warrantyEnabled {
            for item in inventory {
                guard let expiry = item.warrantyExpiry, expiry > now,
                      let fireDate = calendar.date(byAdding: .month, value: -1, to: expiry),
                      fireDate > now
                else { continue }

                requests.append(makeRequest(
                    id: "\(Category.warranty.rawValue).\(item.id.uuidString)",
                    title: item.name,
                    body: "The warranty ends on \(expiry.formatted(date: .abbreviated, time: .omitted)).",
                    fireDate: fireDate,
                    calendar: calendar
                ))
            }
        }

        if replacementEnabled {
            for item in inventory {
                guard let purchase = item.purchaseDate,
                      let fireDate = calendar.date(byAdding: .month, value: item.effectiveServiceLifeMonths, to: purchase),
                      fireDate > now
                else { continue }

                let years = max(item.effectiveServiceLifeMonths / 12, 1)
                requests.append(makeRequest(
                    id: "\(Category.replacement.rawValue).\(item.id.uuidString)",
                    title: item.name,
                    body: "It's been about \(years) \(years == 1 ? "year" : "years"). Worth a look — plenty last longer.",
                    fireDate: fireDate,
                    calendar: calendar
                ))
            }
        }

        // Soonest first, so the cap trims the most distant reminders rather than
        // an arbitrary selection.
        let trimmed = requests
            .sorted { lhs, rhs in
                (fireDate(of: lhs) ?? .distantFuture) < (fireDate(of: rhs) ?? .distantFuture)
            }
            .prefix(maximumPending)

        for request in trimmed {
            try? await center.add(request)
        }
    }

    func cancelAll() {
        center.removeAllPendingNotificationRequests()
    }

    // MARK: Helpers

    private func makeRequest(
        id: String,
        title: String,
        body: String,
        fireDate: Date,
        calendar: Calendar
    ) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default

        // Fired at 10am local, because a reminder about hardware is not urgent
        // and should never arrive in the middle of the night.
        var components = calendar.dateComponents([.year, .month, .day], from: fireDate)
        components.hour = 10
        components.minute = 0

        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        return UNNotificationRequest(identifier: id, content: content, trigger: trigger)
    }

    private func fireDate(of request: UNNotificationRequest) -> Date? {
        (request.trigger as? UNCalendarNotificationTrigger)?.nextTriggerDate()
    }
}
