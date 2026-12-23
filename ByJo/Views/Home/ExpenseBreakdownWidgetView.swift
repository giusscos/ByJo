//
//  ExpenseBreakdownWidgetView.swift
//  ByJo
//

import SwiftData
import SwiftUI

struct ExpenseBreakdownWidgetView: View {
    @Query var assets: [Asset]

    @State private var selectedRange: DateRangeOption = .month

    private let rangeOptions: [DateRangeOption] = [.month, .threeMonths, .sixMonths, .year, .all]
    private let palette: [Color] = [.red, .orange, .indigo, .cyan, .pink, .green, .blue, .purple]

    private var slices: [DonutSlice] {
        let range = selectedRange.dateRange
        let expenses = assets.flatMap { $0.operations ?? [] }
            .filter { $0.amount < 0 && $0.date >= range.startDate && $0.date <= range.endDate && $0.isCashFlow }

        guard !expenses.isEmpty else { return [] }

        var byCategory: [String: (label: String, total: Decimal)] = [:]
        for op in expenses {
            let key = op.category?.name ?? "Other"
            let existing = byCategory[key] ?? (label: key, total: 0)
            byCategory[key] = (label: existing.label, total: existing.total + op.amount)
        }

        let total = byCategory.values.reduce(0.0) { $0 + abs(NSDecimalNumber(decimal: $1.total).doubleValue) }
        guard total > 0 else { return [] }

        // Sorted before the colors are given out, so a category keeps its color between redraws.
        return byCategory.values
            .sorted { ($0.total, $0.label) < ($1.total, $1.label) }
            .enumerated()
            .map { index, entry in
                let value = abs(NSDecimalNumber(decimal: entry.total).doubleValue)
                return DonutSlice(
                    id: entry.label,
                    label: entry.label,
                    percent: value / total * 100,
                    amount: value,
                    color: palette[index % palette.count]
                )
            }
    }

    var body: some View {
        let slices = slices
        if !slices.isEmpty {
            Section {
                VStack(alignment: .leading, spacing: 16) {
                    AdaptiveStack {
                        Text("Expense Breakdown")
                            .font(.headline)
                            .foregroundStyle(.secondary)

                        Spacer()

                        Picker("Timeframe", selection: $selectedRange) {
                            ForEach(rangeOptions, id: \.self) { option in
                                Text(option.label).tag(option)
                            }
                        }
                        .labelsHidden()
                        .pickerStyle(.menu)
                    }

                    DonutChartView(title: "Expense Breakdown", slices: slices, legend: .amount)
                        .id(selectedRange)
                }
                .padding(.vertical, 8)
            }
        }
    }
}

#Preview {
    ExpenseBreakdownWidgetView()
}
