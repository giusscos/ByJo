//
//  SavingsRateTrendWidgetView.swift
//  ByJo
//

import Charts
import SwiftData
import SwiftUI

private struct MonthRate: Identifiable {
    let month: Date
    let rate: Double
    let hasData: Bool

    var id: Date { month }
}

struct SavingsRateTrendWidgetView: View {
    @Query var assets: [Asset]

    private var monthlyRates: [MonthRate] {
        let calendar = Calendar.current
        let now = Date()
        let allOps = assets.flatMap { $0.operations ?? [] }

        return (0..<6).compactMap { offset -> MonthRate? in
            let monthsAgo = -(5 - offset)
            guard let monthDate = calendar.date(byAdding: .month, value: monthsAgo, to: now),
                  let start = calendar.date(from: calendar.dateComponents([.year, .month], from: monthDate)),
                  let end = calendar.date(byAdding: DateComponents(month: 1, second: -1), to: start)
            else { return nil }

            let ops = allOps.filter { $0.date >= start && $0.date <= end && $0.isCashFlow }
            let inflow = ops.filter { $0.amount > 0 }.reduce(Decimal(0)) { $0 + $1.amount }
            let outflow = ops.filter { $0.amount < 0 }.reduce(Decimal(0)) { $0 + abs($1.amount) }

            if inflow > 0 {
                let rate = max(0.0, min(1.0, NSDecimalNumber(decimal: (inflow - outflow) / inflow).doubleValue))
                return MonthRate(month: start, rate: rate, hasData: true)
            } else {
                return MonthRate(month: start, rate: 0.0, hasData: false)
            }
        }
    }

    var body: some View {
        let points = monthlyRates.filter { $0.hasData }
        if !points.isEmpty {
            Section {
                SavingsRateTrendChart(points: points)
                    .padding(.vertical, 8)
            }
        }
    }
}

/// Shows the latest month until the user selects another point.
private struct SavingsRateTrendChart: View {
    let points: [MonthRate]

    @State private var selectedMonth: Date?

    private var selected: MonthRate? { points.first { $0.month == selectedMonth } }

    private func rateColor(_ rate: Double) -> Color {
        if rate >= 0.20 { return .green }
        if rate >= 0.10 { return .yellow }
        return .red
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Savings Rate Trend")
                    .font(.headline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                if let shown = selected ?? points.last {
                    Text(shown.rate, format: .percent.precision(.fractionLength(0)))
                        .font(.title2)
                        .fontWeight(.bold)
                        .monospacedDigit()

                    Text(shown.month, format: .dateTime.month(.wide).year())
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundStyle(.secondary)
                }
            }

            Chart(points) { point in
                LineMark(
                    x: .value("Month", point.month, unit: .month),
                    y: .value("Rate", point.rate * 100)
                )
                .foregroundStyle(Color.accentColor)
                .lineStyle(StrokeStyle(lineWidth: 2))
                .interpolationMethod(.monotone)
                .accessibilityHidden(true)

                PointMark(
                    x: .value("Month", point.month, unit: .month),
                    y: .value("Rate", point.rate * 100)
                )
                .foregroundStyle(rateColor(point.rate))
                .symbolSize(selected?.month == point.month ? 160 : 50)
                .accessibilityLabel(Text(point.month, format: .dateTime.month(.wide).year()))
                .accessibilityValue(Text(point.rate, format: .percent.precision(.fractionLength(0))))
            }
            .chartYScale(domain: 0...100)
            .chartXAxis {
                AxisMarks(values: .stride(by: .month)) { value in
                    AxisValueLabel(format: .dateTime.month(.abbreviated), centered: true)
                        .font(.caption2)
                }
            }
            .chartYAxis {
                AxisMarks(values: [0, 10, 20, 50, 100]) { value in
                    AxisValueLabel {
                        if let d = value.as(Double.self) {
                            Text("\(Int(d))%")
                                .font(.caption2)
                        }
                    }
                    AxisGridLine().foregroundStyle(Color.secondary.opacity(0.15))
                }
            }
            // Axis labels overlap past this size; the header shows the values at full size.
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
            .chartSelection($selectedMonth) { proxy, location in
                guard let date = proxy.value(atX: location.x, as: Date.self) else { return nil }
                return (points.last { $0.month <= date } ?? points.first)?.month
            }
            .frame(height: 140)
            .accessibilityLabel(Text("Savings Rate Trend"))

            AdaptiveStack {
                Label { Text("≥20% great") } icon: { Image(systemName: "circle.fill").foregroundStyle(.green) }
                Spacer(minLength: 0)
                Label { Text("10–20% ok") } icon: { Image(systemName: "circle.fill").foregroundStyle(.yellow) }
                Spacer(minLength: 0)
                Label { Text("<10% low") } icon: { Image(systemName: "circle.fill").foregroundStyle(.red) }
            }
            .font(.caption2)
            .foregroundStyle(.secondary)
        }
    }
}

#Preview {
    SavingsRateTrendWidgetView()
}
