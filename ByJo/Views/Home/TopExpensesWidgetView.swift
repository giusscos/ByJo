//
//  TopExpensesWidgetView.swift
//  ByJo
//

import SwiftData
import SwiftUI

struct TopExpensesWidgetView: View {
    @AppStorage("currencyCode") var currencyCode: CurrencyCode = .usd
    @AppStorage("compactNumber") var compactNumber: Bool = true

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Query var assets: [Asset]

    private var topExpenses: [AssetOperation] {
        let range = DateRangeOption.month.dateRange
        let filtered = assets
            .flatMap { $0.operations ?? [] }
            .filter { $0.date >= range.startDate && $0.date <= range.endDate && $0.amount < 0 && $0.isCashFlow }
        let sorted = filtered.sorted { (a: AssetOperation, b: AssetOperation) -> Bool in
            let absA: Decimal = a.amount < 0 ? -a.amount : a.amount
            let absB: Decimal = b.amount < 0 ? -b.amount : b.amount
            return absA > absB
        }
        return Array(sorted.prefix(3))
    }

    private var maxExpense: Double {
        guard let first = topExpenses.first else { return 1 }
        return abs(NSDecimalNumber(decimal: first.amount).doubleValue)
    }

    var body: some View {
        if !assets.isEmpty && !topExpenses.isEmpty {
            Section {
                VStack(alignment: .leading, spacing: 20) {
                    Text("Top Expenses")
                        .font(.headline)
                        .foregroundStyle(.secondary)

                    ForEach(Array(topExpenses.enumerated()), id: \.offset) { index, op in
                        VStack(alignment: .leading, spacing: 6) {
                            AdaptiveStack {
                                Text(op.name)
                                    .font(.subheadline)
                                    .fontWeight(.medium)
                                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? 3 : 1)

                                Spacer(minLength: 0)

                                Text(abs(op.amount), format: compactNumber
                                     ? .currency(code: currencyCode.rawValue).notation(.compactName)
                                     : .currency(code: currencyCode.rawValue))
                                    .font(.subheadline)
                                    .fontWeight(.semibold)
                                    .foregroundStyle(.red)
                                    .contentTransition(.numericText(value: compactNumber ? 0 : 1))
                            }

                            GeometryReader { geo in
                                let ratio = abs(NSDecimalNumber(decimal: op.amount).doubleValue) / maxExpense
                                Capsule()
                                    .fill(Color.red.opacity(0.8 - Double(index) * 0.2))
                                    .frame(width: max(0, geo.size.width * ratio), height: 6)
                                    .motionAnimation(.spring(response: 0.6, dampingFraction: 0.8), value: ratio)
                            }
                            .frame(height: 6)
                            .accessibilityHidden(true)
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Text(op.name))
                        .accessibilityValue(Text(abs(op.amount).accessibilityCurrency(currencyCode)))
                    }
                }
                .padding(.vertical, 8)
            }
        }
    }
}

#Preview {
    TopExpensesWidgetView()
}
