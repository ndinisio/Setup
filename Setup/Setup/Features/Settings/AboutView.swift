//
//  AboutView.swift
//  setup
//

import SwiftUI

struct AboutView: View {

    var body: some View {
        Form {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Text("setup")
                        .font(.largeTitle.weight(.semibold))
                    Text("Keep track of the technology you own, and understand what to do with it.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 6)
                .accessibilityElement(children: .combine)
            }

            Section {
                LabeledContent("Version", value: SettingsView.versionString)
            }

            Section {
                Text("setup is built to be useful without AI. Ages, compatibility, redundancy and setup health are worked out on this device from what you've recorded, and they don't change when you're offline.")
                    .font(.subheadline)
                    .fixedSize(horizontal: false, vertical: true)

                Text("When AI is set up it adds judgement on top of that: whether something is worth buying, how one item fits with the rest, and answers to questions. It never changes your data.")
                    .font(.subheadline)
                    .fixedSize(horizontal: false, vertical: true)
            } header: {
                Text("How it works")
            }

            Section {
                Text("setup has no current pricing or availability information and will say so rather than guess. A recommendation not to buy something is a real answer.")
                    .font(.subheadline)
                    .fixedSize(horizontal: false, vertical: true)
            } header: {
                Text("What it won't do")
            }
        }
        .navigationTitle("About")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    NavigationStack { AboutView() }
}
