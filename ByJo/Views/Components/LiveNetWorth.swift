//
//  LiveNetWorth.swift
//  ByJo
//

import SwiftUI

/// Made-up amounts that move a little at random, for the welcome and paywall previews.
/// The total is always the sum of the parts. Never for the user's own money.
struct SampleWealth {
    private(set) var savings = 24_000
    private(set) var investments = 30_500
    private(set) var loan = -6_250
    /// The last movement, or 0 before the first one.
    private(set) var change = 0

    var netWorth: Int { savings + investments + loan }

    mutating func move() {
        let before = netWorth
        switch Int.random(in: 0..<5) {
        case 0: savings = Self.moved(savings, by: 40...400, within: 22_500...25_800)
        case 1: loan = Self.moved(loan, by: 50...180, within: -6_600 ... -5_800)
        default: investments = Self.moved(investments, by: 120...980, within: 27_500...33_900)
        }
        change = netWorth - before
    }

    /// Up or down at random, turning back at the limits so the example stays believable.
    private static func moved(_ value: Int, by step: ClosedRange<Int>, within limits: ClosedRange<Int>) -> Int {
        let amount = Int.random(in: step)
        let next = Bool.random() ? value + amount : value - amount
        if next > limits.upperBound { return value - amount }
        if next < limits.lowerBound { return value + amount }
        return next
    }
}

extension View {
    /// Keeps the sample amounts moving while the view is on screen. Still with Reduce Motion.
    func moving(_ wealth: Binding<SampleWealth>) -> some View {
        modifier(MovingWealth(wealth: wealth))
    }
}

private struct MovingWealth: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Binding var wealth: SampleWealth

    func body(content: Content) -> some View {
        content.task(id: reduceMotion) {
            guard !reduceMotion else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(Double.random(in: 1.3...2.3)))
                guard !Task.isCancelled else { return }
                withAnimation(.snappy(duration: 0.6)) { wealth.move() }
            }
        }
    }
}

/// An amount whose digits roll when it changes.
struct RollingAmount: View {
    let amount: Double
    let currencyCode: CurrencyCode
    var fractionDigits = 0

    var body: some View {
        Text(amount, format: .currency(code: currencyCode.rawValue).precision(.fractionLength(fractionDigits)))
            .monospacedDigit()
            .contentTransition(.numericText(value: amount))
    }
}

/// How much the sample amount just moved, with its arrow.
struct SampleChange: View {
    let change: Int
    let currencyCode: CurrencyCode

    var body: some View {
        HStack(spacing: 2) {
            Image(systemName: change >= 0 ? "arrow.up" : "arrow.down")
                .contentTransition(.symbolEffect(.replace))
            RollingAmount(amount: Double(abs(change)), currencyCode: currencyCode)
        }
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(Color.trend(up: change >= 0))
        // Keeps its line before the first movement.
        .opacity(change == 0 ? 0 : 1)
    }
}
