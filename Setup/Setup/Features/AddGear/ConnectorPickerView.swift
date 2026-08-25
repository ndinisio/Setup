//
//  ConnectorPickerView.swift
//  setup
//
//  Choosing what an item plugs into.
//
//  The list leads with the handful of standards most things actually use, then
//  everything else grouped by how current it is. That ordering is the difference
//  between a two-tap job and scrolling an alphabetical list of twenty-one ports.
//

import SwiftUI

struct ConnectorPickerView: View {

    @Binding var selection: Set<Connector>
    @Environment(\.dismiss) private var dismiss

    private var suggested: [Connector] {
        Connector.commonlyUsed
    }

    private func others(_ maturity: Connector.Maturity) -> [Connector] {
        Connector.allCases
            .filter { $0.maturity == maturity && !suggested.contains($0) }
            .sorted { $0.displayName < $1.displayName }
    }

    var body: some View {
        List {
            Section("Common") {
                ForEach(suggested) { connector in
                    row(connector)
                }
            }

            let mature = others(.mature)
            if !mature.isEmpty {
                Section("Also widely used") {
                    ForEach(mature) { connector in row(connector) }
                }
            }

            let current = others(.current)
            if !current.isEmpty {
                Section("Current standards") {
                    ForEach(current) { connector in row(connector) }
                }
            }

            let legacy = others(.legacy)
            if !legacy.isEmpty {
                Section {
                    ForEach(legacy) { connector in row(connector) }
                } header: {
                    Text("Older standards")
                } footer: {
                    Text("Recording these is useful — it's how setup spots a cable that no longer connects to anything.")
                }
            }
        }
        .navigationTitle("Connects Over")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func row(_ connector: Connector) -> some View {
        Button {
            toggle(connector)
        } label: {
            HStack {
                Label(connector.displayName, systemImage: connector.symbolName)
                    .foregroundStyle(.primary)
                Spacer()
                if selection.contains(connector) {
                    Image(systemName: "checkmark")
                        .foregroundStyle(.tint)
                }
            }
            .contentShape(Rectangle())
        }
        .accessibilityAddTraits(selection.contains(connector) ? [.isSelected] : [])
        .accessibilityLabel(Text(connector.displayName))
    }

    private func toggle(_ connector: Connector) {
        if selection.contains(connector) {
            selection.remove(connector)
        } else {
            selection.insert(connector)
        }
    }
}

#Preview {
    @Previewable @State var selection: Set<Connector> = [.usbC, .bluetooth]
    NavigationStack {
        ConnectorPickerView(selection: $selection)
    }
}
