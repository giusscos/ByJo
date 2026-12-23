//
//  NetWorthHistoryWidgetView.swift
//  ByJo
//

import SwiftData
import SwiftUI

struct NetWorthHistoryWidgetView: View {
    @Query var assets: [Asset]

    @State private var selectedRange: DateRangeOption = .month
    @State private var showProjection: Bool = false

    private var currentNetWorth: Double {
        assets.reduce(0.0) { $0 + NSDecimalNumber(decimal: $1.calculateCurrentBalance()).doubleValue }
    }

    private var points: [BalancePoint] {
        guard !assets.isEmpty else { return [] }
        let calendar = Calendar.current
        let now = Date()

        let start: Date
        if case .all = selectedRange {
            // An asset's own date matters after importing past balances: its first one has no operation.
            let earliest = (assets.flatMap { $0.operations ?? [] }.map(\.date) + assets.map(\.timestamp)).min()
            start = earliest.map { calendar.startOfDay(for: $0) } ?? now
        } else {
            start = calendar.startOfDay(for: selectedRange.rollingStartDate)
        }
        guard start < now else { return [BalancePoint(date: now, value: currentNetWorth)] }

        let totalDays = calendar.dateComponents([.day], from: start, to: now).day ?? 0
        let stepDays: Int = {
            switch totalDays {
            case 0...31:   return 1
            case 32...90:  return 3
            case 91...365: return 7
            default:       return 30
            }
        }()

        var result: [BalancePoint] = []
        var current = start
        while current <= now {
            result.append(BalancePoint(date: current, value: netWorthAt(current)))
            guard let next = calendar.date(byAdding: .day, value: stepDays, to: current), next <= now else { break }
            current = next
        }
        result.append(BalancePoint(date: now, value: currentNetWorth))
        return result
    }

    private func netWorthAt(_ date: Date) -> Double {
        assets.reduce(0.0) { sum, asset in
            let balance = asset.initialBalance + (asset.operations ?? [])
                .filter { $0.date <= date }
                .reduce(Decimal(0)) { $0 + $1.amount }
            return sum + NSDecimalNumber(decimal: balance).doubleValue
        }
    }

    private var monthlyRecurringNet: Double {
        assets.flatMap { $0.operations ?? [] }
            .filter { $0.frequency != .single }
            .reduce(0.0) { sum, op in
                let monthly: Decimal
                switch op.frequency {
                case .single:  monthly = 0
                case .daily:   monthly = op.amount * 30
                case .weekly:  monthly = op.amount * 4
                case .monthly: monthly = op.amount
                case .yearly:  monthly = op.amount / 12
                }
                return sum + NSDecimalNumber(decimal: monthly).doubleValue
            }
    }

    private var projectionPoints: [BalancePoint] {
        guard showProjection else { return [] }
        let net = monthlyRecurringNet
        let netWorth = currentNetWorth
        let now = Date()
        let calendar = Calendar.current
        var result = [BalancePoint(date: now, value: netWorth, isForecast: true)]
        for month in 1...12 {
            guard let date = calendar.date(byAdding: .month, value: month, to: now) else { continue }
            result.append(BalancePoint(date: date, value: netWorth + net * Double(month), isForecast: true))
        }
        return result
    }

    var body: some View {
        if !assets.isEmpty {
            Section {
                BalanceTrendView(
                    title: "Net Worth History",
                    points: points,
                    forecast: projectionPoints,
                    selectedRange: $selectedRange
                ) {
                    Button {
                        withMotionAnimation { showProjection.toggle() }
                    } label: {
                        Text("Forecast")
                            .font(.caption2)
                            .fontWeight(.semibold)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(showProjection ? Color.accentColor : Color.secondary.opacity(0.15))
                            .foregroundStyle(showProjection ? .white : .secondary)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(showProjection ? .isSelected : [])
                    .accessibilityHint(Text("Shows the next 12 months based on your recurring operations"))
                }
                .padding(.vertical, 8)
            }
        }
    }
}

#Preview {
    NetWorthHistoryWidgetView()
}
