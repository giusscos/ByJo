//
//  SpendingTrendsWidgetView.swift
//  ByJo
//

import Charts
import SwiftData
import SwiftUI

private struct MonthBucket: Identifiable {
    let month: Date
    let amount: Double

    var id: Date { month }
}

struct SpendingTrendsWidgetView: View {
    @Query var assets: [Asset]

    @State private var lookback: Int = 6

    private let lookbackOptions: [(label: String, months: Int)] = [
        ("3M", 3), ("6M", 6), ("12M", 12)
    ]

    private var monthlyExpenses: [MonthBucket] {
        let calendar = Calendar.current
        let now = Date()
        let allOps = assets.flatMap { $0.operations ?? [] }

        return (0..<lookback).compactMap { offset -> MonthBucket? in
            let monthsAgo = -(lookback - 1 - offset)
            guard let monthDate = calendar.date(byAdding: .month, value: monthsAgo, to: now),
                  let start = calendar.date(from: calendar.dateComponents([.year, .month], from: monthDate)),
                  let end = calendar.date(byAdding: DateComponents(month: 1, second: -1), to: start)
            else { return nil }

            let total = allOps
                .filter { $0.amount < 0 && $0.date >= start && $0.date <= end && $0.isCashFlow }
                .reduce(0.0) { $0 + abs(NSDecimalNumber(decimal: $1.amount).doubleValue) }

            return MonthBucket(month: start, amount: total)
        }
    }

    var body: some View {
        let buckets = monthlyExpenses
        if buckets.contains(where: { $0.amount > 0 }) {
            Section {
                SpendingTrendsChart(buckets: buckets) {
                    Picker("Timeframe", selection: $lookback) {
                        ForEach(lookbackOptions, id: \.months) { opt in
                            Text(opt.label).tag(opt.months)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                }
                .padding(.vertical, 8)
            }
        }
    }
}

/// Shows the latest month until the user selects another bar.
private struct SpendingTrendsChart<Accessory: View>: View {
    @AppStorage("currencyCode") private var currencyCode: CurrencyCode = .usd
    @AppStorage("compactNumber") private var compactNumber: Bool = true

    let buckets: [MonthBucket]
    @ViewBuilder var accessory: () -> Accessory

    @State private var selectedMonth: Date?

    private var selected: MonthBucket? { buckets.first { $0.month == selectedMonth } }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            AdaptiveStack(verticalAlignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Spending Trends")
                        .font(.headline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    if let shown = selected ?? buckets.last {
                        Text(shown.amount, format: .currency(code: currencyCode.rawValue))
                            .font(.title2)
                            .fontWeight(.bold)
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)

                        Text(shown.month, format: .dateTime.month(.wide).year())
                            .font(.caption)
                            .fontWeight(.semibold)
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer()

                accessory()
            }

            Chart(buckets) { bucket in
                BarMark(
                    x: .value("Month", bucket.month, unit: .month),
                    y: .value("Expenses", bucket.amount)
                )
                .foregroundStyle(Color.accentColor.gradient)
                .opacity(selected == nil || selected?.month == bucket.month ? 1 : 0.35)
                .cornerRadius(4)
                .accessibilityLabel(Text(bucket.month, format: .dateTime.month(.wide).year()))
                .accessibilityValue(Text(bucket.amount.accessibilityCurrency(currencyCode)))
            }
            .chartXAxis {
                AxisMarks(values: .stride(by: .month)) { value in
                    AxisValueLabel(format: .dateTime.month(.abbreviated), centered: true)
                        .font(.caption2)
                }
            }
            .chartYAxis {
                AxisMarks { value in
                    AxisValueLabel {
                        if let d = value.as(Double.self) {
                            Text(d, format: compactNumber
                                 ? .currency(code: currencyCode.rawValue).notation(.compactName)
                                 : .currency(code: currencyCode.rawValue))
                                .font(.caption2)
                                .contentTransition(.numericText(value: compactNumber ? 0 : 1))
                        }
                    }
                    AxisGridLine().foregroundStyle(Color.secondary.opacity(0.15))
                }
            }
            // Axis labels overlap past this size; the header shows the values at full size.
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
            .chartSelection($selectedMonth) { proxy, location in
                guard let date = proxy.value(atX: location.x, as: Date.self) else { return nil }
                return (buckets.last { $0.month <= date } ?? buckets.first)?.month
            }
            .frame(height: 160)
            .accessibilityLabel(Text("Spending Trends"))
        }
    }
}

#Preview {
    SpendingTrendsWidgetView()
}
