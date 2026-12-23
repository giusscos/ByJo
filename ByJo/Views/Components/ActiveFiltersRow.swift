//
//  ActiveFiltersRow.swift
//  ByJo
//

import SwiftUI

/// First row of a filtered list: which filters are on, and one tap to clear them, so a
/// short list never looks like missing data.
struct ActiveFiltersRow: View {
    let names: [String]
    let onClear: () -> Void

    var body: some View {
        Section {
            AdaptiveStack {
                Label {
                    Text(verbatim: names.formatted(.list(type: .and, width: .narrow)))
                } icon: {
                    Image(systemName: "line.3.horizontal.decrease")
                        .foregroundStyle(.tint)
                }
                .font(.subheadline)
                .lineLimit(2)

                Spacer(minLength: 8)

                Button("Clear Filter") {
                    withAnimation { onClear() }
                }
                .font(.subheadline.weight(.semibold))
                .buttonStyle(.borderless)
            }
        }
    }
}

/// Toolbar label of a list's filter and sort menu; filled while a filter is on.
struct FilterMenuLabel: View {
    let isActive: Bool

    var body: some View {
        Label("Filter and Sort", systemImage: isActive ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease")
            .accessibilityAddTraits(isActive ? .isSelected : [])
    }
}
