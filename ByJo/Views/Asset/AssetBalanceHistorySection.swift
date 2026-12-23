//
//  AssetBalanceHistorySection.swift
//  ByJo
//

import SwiftUI

struct AssetBalanceHistorySection: View {
    var asset: Asset

    @State private var selectedRange: DateRangeOption = .all

    private var currentBalance: Double {
        NSDecimalNumber(decimal: asset.calculateCurrentBalance()).doubleValue
    }

    private var points: [BalancePoint] {
        let calendar = Calendar.current
        let now = Date()

        let start: Date
        if case .all = selectedRange {
            let earliestOp = (asset.operations ?? []).map(\.date).min()
            let candidate = earliestOp.map { calendar.startOfDay(for: $0) } ?? calendar.startOfDay(for: asset.timestamp)
            start = min(candidate, calendar.startOfDay(for: asset.timestamp))
        } else {
            start = calendar.startOfDay(for: selectedRange.rollingStartDate)
        }
        guard start < now else { return [BalancePoint(date: now, value: currentBalance)] }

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
            let balance = NSDecimalNumber(decimal: asset.calculateBalance(at: current)).doubleValue
            result.append(BalancePoint(date: current, value: balance))
            guard let next = calendar.date(byAdding: .day, value: stepDays, to: current), next <= now else { break }
            current = next
        }
        result.append(BalancePoint(date: now, value: currentBalance))
        return result
    }

    var body: some View {
        Section {
            BalanceTrendView(title: "Balance history", points: points, selectedRange: $selectedRange)
                .padding(.vertical, 8)
        }
    }
}

#Preview {
    List {
        AssetBalanceHistorySection(asset: Asset(name: "Bitcoin", type: .crypto, initialBalance: 3500))
    }
}
