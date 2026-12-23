//
//  AssetAllocationWidgetView.swift
//  ByJo
//

import SwiftData
import SwiftUI

struct AssetAllocationWidgetView: View {
    @Query var assets: [Asset]

    private let palette: [Color] = [.blue, .green, .orange, .purple, .cyan, .pink, .yellow, .indigo]

    private var slices: [DonutSlice] {
        let positiveAssets = assets.filter {
            NSDecimalNumber(decimal: $0.calculateCurrentBalance()).doubleValue > 0
        }
        guard !positiveAssets.isEmpty else { return [] }

        let total = positiveAssets.reduce(0.0) {
            $0 + NSDecimalNumber(decimal: $1.calculateCurrentBalance()).doubleValue
        }
        guard total > 0 else { return [] }

        return positiveAssets
            .enumerated()
            .map { index, asset in
                let value = NSDecimalNumber(decimal: asset.calculateCurrentBalance()).doubleValue
                return DonutSlice(
                    id: asset.id.uuidString,
                    label: asset.name,
                    percent: value / total * 100,
                    amount: value,
                    color: palette[index % palette.count]
                )
            }
            .sorted { $0.percent > $1.percent }
    }

    var body: some View {
        let slices = slices
        if !slices.isEmpty {
            Section {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Asset Allocation")
                        .font(.headline)
                        .foregroundStyle(.secondary)

                    DonutChartView(title: "Asset Allocation", slices: slices, legend: .percent)
                }
                .padding(.vertical, 8)
            }
        }
    }
}

#Preview {
    AssetAllocationWidgetView()
}
