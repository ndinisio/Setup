//
//  StatusLabel.swift
//  setup
//
//  Status, said twice: a symbol and a word.
//
//  Colour is the third channel, never the only one. Read with VoiceOver, seen in
//  greyscale, or seen by someone who doesn't distinguish green from orange, these
//  still say the same thing.
//

import SwiftUI

struct LifecycleStatusLabel: View {
    let status: LifecycleStatus
    var showsText: Bool = true

    var body: some View {
        Label {
            if showsText {
                Text(status.displayName)
            }
        } icon: {
            Image(systemName: status.symbolName)
                .foregroundStyle(status.tint)
        }
        .font(.subheadline)
        .accessibilityLabel(Text("Status: \(status.displayName)"))
    }
}

struct HealthRatingLabel: View {
    let rating: HealthRating

    var body: some View {
        Label {
            Text(rating.displayName)
        } icon: {
            Image(systemName: rating.symbolName)
                .foregroundStyle(rating.tint)
        }
        .accessibilityLabel(Text(rating.displayName))
    }
}

/// The small status dot used in dense list rows, where a full label wouldn't fit.
/// It carries an accessibility label so it is never silent to VoiceOver.
struct LifecycleStatusIndicator: View {
    let status: LifecycleStatus

    var body: some View {
        Image(systemName: status.symbolName)
            .font(.footnote)
            .foregroundStyle(status.tint)
            .accessibilityLabel(Text(status.displayName))
    }
}

#Preview {
    List {
        ForEach(LifecycleStatus.allCases, id: \.self) { status in
            LifecycleStatusLabel(status: status)
        }
        ForEach(HealthRating.allCases, id: \.self) { rating in
            HealthRatingLabel(rating: rating)
        }
    }
}
