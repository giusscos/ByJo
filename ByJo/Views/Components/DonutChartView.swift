//
//  DonutChartView.swift
//  ByJo
//
//  A donut chart with a legend. Selecting a slice, on the chart or in the legend, highlights it
//  and shows its other figure in the middle.
//

import Charts
import SwiftUI

struct DonutSlice: Identifiable {
    let id: String
    let label: String
    /// Share of the total, 0...100.
    let percent: Double
    let amount: Double
    let color: Color
}

struct DonutChartView: View {
    enum Figure { case percent, amount }

    @AppStorage("currencyCode") private var currencyCode: CurrencyCode = .usd
    @AppStorage("compactNumber") private var compactNumber: Bool = true

    let title: LocalizedStringKey
    /// Largest first.
    let slices: [DonutSlice]
    /// The figure in the legend; the middle of the donut shows the other one.
    let legend: Figure

    @State private var selectedID: String?

    private var selected: DonutSlice? { slices.first { $0.id == selectedID } }

    /// The five largest slices, with the selected one in last place when it isn't among them.
    private var legendSlices: [DonutSlice] {
        let top = Array(slices.prefix(5))
        guard let selected, !top.contains(where: { $0.id == selected.id }) else { return top }
        return top.dropLast() + [selected]
    }

    private func text(_ slice: DonutSlice, _ figure: Figure) -> String {
        switch figure {
        case .percent:
            return (slice.percent / 100).formatted(.percent.precision(.fractionLength(0)))
        case .amount:
            let style = FloatingPointFormatStyle<Double>.Currency(code: currencyCode.rawValue)
            return slice.amount.formatted(compactNumber ? style.notation(.compactName) : style)
        }
    }

    private func isDimmed(_ slice: DonutSlice) -> Bool { selected != nil && selected?.id != slice.id }

    var body: some View {
        AdaptiveStack(spacing: 24) {
            Chart(slices) { slice in
                SectorMark(
                    angle: .value("Value", slice.percent),
                    innerRadius: .ratio(0.6),
                    angularInset: 2
                )
                .foregroundStyle(slice.color)
                .opacity(isDimmed(slice) ? 0.3 : 1)
                .cornerRadius(4)
                .accessibilityLabel(Text(slice.label))
                .accessibilityValue(Text(legend == .percent ? text(slice, .percent) : slice.amount.accessibilityCurrency(currencyCode)))
            }
            .donutSelection($selectedID, slices: slices.map { ($0.id, $0.percent) })
            .frame(width: 124, height: 124)
            .overlay {
                if let selected {
                    Text(text(selected, legend == .percent ? .amount : .percent))
                        .font(.footnote)
                        .fontWeight(.bold)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .frame(width: 62)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .accessibilityLabel(Text(title))

            VStack(alignment: .leading, spacing: 0) {
                ForEach(legendSlices) { slice in
                    Button {
                        selectedID = selectedID == slice.id ? nil : slice.id
                    } label: {
                        HStack(spacing: 8) {
                            Circle()
                                .fill(slice.color)
                                .frame(width: 8, height: 8)

                            Text(slice.label)
                                .font(.caption)
                                .fontWeight(selected?.id == slice.id ? .semibold : .regular)
                                .foregroundStyle(.primary)
                                .lineLimit(1)

                            Spacer()

                            Text(text(slice, legend))
                                .font(.caption)
                                .fontWeight(.semibold)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 5)
                        .contentShape(Rectangle())
                        .opacity(isDimmed(slice) ? 0.5 : 1)
                    }
                    .buttonStyle(.plain)
                }
            }
            // The chart's marks already read each slice; the legend would repeat them.
            .accessibilityHidden(true)
        }
        .motionAnimation(.easeOut(duration: 0.15), value: selectedID)
    }
}
