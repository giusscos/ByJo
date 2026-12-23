//
//  FeatureScenes.swift
//  ByJo
//
//  Small looping scenes that show what a feature does, with made-up data. Used by the
//  onboarding tour and at the top of the paywall. VoiceOver skips them: the text next to
//  them says the same thing.
//

import SwiftUI

// MARK: - Playback

private extension View {
    /// Walks `step` through `0..<count` in a loop while `isPlaying`. With Reduce Motion it
    /// shows the last step, where everything is in place, and stays there.
    func plays(_ step: Binding<Int>, count: Int, interval: Double, isPlaying: Bool) -> some View {
        modifier(ScenePlayer(step: step, count: count, interval: interval, isPlaying: isPlaying))
    }

    func sceneCard() -> some View {
        self
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
            .padding(16)
            .frame(maxWidth: .infinity)
            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 24))
            .accessibilityHidden(true)
    }
}

private struct ScenePlayer: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Binding var step: Int
    let count: Int
    let interval: Double
    let isPlaying: Bool

    func body(content: Content) -> some View {
        content.task(id: isPlaying && !reduceMotion) {
            guard !reduceMotion else {
                step = count - 1
                return
            }
            guard isPlaying else { return }
            step = 0
            while !Task.isCancelled {
                // The empty start passes quickly and the finished picture stays a little longer.
                let pause = step == 0 ? 0.4 : step == count - 1 ? interval * 2.5 : interval
                try? await Task.sleep(for: .seconds(pause))
                guard !Task.isCancelled else { return }
                withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) { step = (step + 1) % count }
            }
        }
    }
}

private struct SceneIcon: View {
    let name: String
    let color: Color

    var body: some View {
        Image(systemName: name)
            .font(.subheadline)
            .foregroundStyle(.white)
            .frame(width: 32, height: 32)
            .background(color.gradient, in: RoundedRectangle(cornerRadius: 8))
    }
}

/// Says the amount is made up, so nobody takes it for their own.
private struct ExampleNetWorthTitle: View {
    var body: some View {
        HStack(spacing: 4) {
            Text("Net Worth")
            Text(verbatim: "·")
            Text("Example")
        }
    }
}

// MARK: - Net worth

/// A sample net worth that keeps moving. Marked as an example: on the paywall it could be
/// taken for the user's own.
struct NetWorthScene: View {
    let currencyCode: CurrencyCode
    @State private var wealth = SampleWealth()

    var body: some View {
        VStack(spacing: 4) {
            ExampleNetWorthTitle()
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            RollingAmount(amount: Double(wealth.netWorth), currencyCode: currencyCode)
                .font(.system(size: 44, weight: .bold, design: .rounded))
                .minimumScaleFactor(0.5)
                .lineLimit(1)
            SampleChange(change: wealth.change, currencyCode: currencyCode)
        }
        .moving($wealth)
        .sceneCard()
    }
}

// MARK: - Wallet auto-log

/// Pay with a tap, and the purchase appears in the list while the balance goes down.
struct AutoLogScene: View {
    let currencyCode: CurrencyCode
    var isPlaying = true
    @State private var step = 0

    private struct Purchase: Identifiable {
        let id: Int
        let name: LocalizedStringKey
        let icon: String
        let color: Color
        let amount: Double
    }

    private let purchases = [
        Purchase(id: 0, name: "Coffee shop", icon: "cup.and.saucer.fill", color: .brown, amount: 3.8),
        Purchase(id: 1, name: "Groceries", icon: "cart.fill", color: .orange, amount: 42.5)
    ]

    /// Steps: 0 ready, 1 tap, 2 logged, 3 tap, 4 logged.
    private var logged: [Purchase] { Array(purchases.prefix(step / 2)) }
    private var isTapping: Bool { step % 2 == 1 }
    private var balance: Double { 2_480 - logged.reduce(0) { $0 + $1.amount } }

    var body: some View {
        VStack(spacing: 20) {
            card
                .padding(.top, 12)

            VStack(spacing: 12) {
                HStack {
                    Text("Bank Account")
                        .foregroundStyle(.secondary)
                    Spacer()
                    RollingAmount(amount: balance, currencyCode: currencyCode, fractionDigits: 2)
                }
                .font(.subheadline.weight(.semibold))

                ForEach(purchases) { purchase in
                    let isLogged = purchase.id < logged.count
                    HStack(spacing: 12) {
                        SceneIcon(name: purchase.icon, color: purchase.color)
                        Text(purchase.name)
                        Spacer()
                        Text(-purchase.amount, format: .currency(code: currencyCode.rawValue))
                            .monospacedDigit()
                    }
                    .font(.subheadline.weight(.medium))
                    .padding(10)
                    .background(Color(.tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 14))
                    .opacity(isLogged ? 1 : 0)
                    .scaleEffect(isLogged ? 1 : 0.85)
                    .offset(y: isLogged ? 0 : -28)
                }
            }
        }
        .plays($step, count: 5, interval: 1.0, isPlaying: isPlaying)
        .sceneCard()
    }

    private var card: some View {
        ZStack {
            ForEach(0..<3, id: \.self) { ring in
                RoundedRectangle(cornerRadius: 22)
                    .stroke(Color.accentColor.opacity(isTapping ? 0 : 0.5), lineWidth: 2)
                    .frame(width: 128, height: 82)
                    .scaleEffect(isTapping ? 1.25 + CGFloat(ring) * 0.2 : 1)
                    .animation(isTapping ? .easeOut(duration: 0.8).delay(Double(ring) * 0.12) : nil, value: isTapping)
            }

            RoundedRectangle(cornerRadius: 14)
                .fill(Color.accentColor.gradient)
                .overlay(alignment: .topTrailing) {
                    Image(systemName: "wave.3.right")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .padding(12)
                }
                .overlay(alignment: .bottomLeading) {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(.white.opacity(0.7))
                        .frame(width: 24, height: 17)
                        .padding(12)
                }
                .frame(width: 128, height: 82)
                .scaleEffect(isTapping ? 0.92 : 1)
                .rotationEffect(.degrees(isTapping ? -4 : 0))
        }
        .frame(height: 104)
    }
}

// MARK: - Recurring operations

/// Each item comes due: a reminder drops in, then the item is ticked off.
struct RecurringScene: View {
    let currencyCode: CurrencyCode
    var isPlaying = true
    /// Two on the paywall, where the plans need the room.
    var rowCount = 3
    @State private var step = 0

    private struct Item: Identifiable {
        let id: Int
        let name: LocalizedStringKey
        let icon: String
        let color: Color
        let amount: Double
    }

    private var items: [Item] {
        Array([
            Item(id: 0, name: "Salary", icon: "briefcase.fill", color: .blue, amount: 2_400),
            Item(id: 1, name: "Rent", icon: "house.fill", color: .indigo, amount: -750),
            Item(id: 2, name: "Streaming", icon: "play.rectangle.fill", color: .purple, amount: -13)
        ].prefix(rowCount))
    }

    /// Odd steps show the reminder for an item, the even one after ticks it off.
    private var dueItem: Item? { step % 2 == 1 ? items[step / 2] : nil }
    private func isDone(_ item: Item) -> Bool { step >= item.id * 2 + 2 }

    var body: some View {
        VStack(spacing: 12) {
            reminder

            ForEach(items) { item in
                HStack(spacing: 12) {
                    SceneIcon(name: item.icon, color: item.color)
                    Text(item.name)
                    Spacer()
                    Text(item.amount, format: .currency(code: currencyCode.rawValue).precision(.fractionLength(0)))
                        .monospacedDigit()
                    Image(systemName: isDone(item) ? "checkmark.circle.fill" : "circle")
                        .font(.title3)
                        .foregroundStyle(isDone(item) ? Color.accentColor : Color(.tertiaryLabel))
                        .contentTransition(.symbolEffect(.replace))
                }
                .font(.subheadline.weight(.medium))
                .padding(10)
                .background(Color(.tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 14))
                .scaleEffect(dueItem?.id == item.id ? 1.03 : 1)
            }
        }
        .plays($step, count: items.count * 2 + 1, interval: 1.1, isPlaying: isPlaying)
        .sceneCard()
    }

    private var reminder: some View {
        let shown = dueItem
        return HStack(spacing: 10) {
            Image(systemName: "bell.badge.fill")
                .foregroundStyle(Color.accentColor)
            VStack(alignment: .leading, spacing: 1) {
                Text("Recurring operation")
                    .font(.caption.weight(.semibold))
                Text((shown ?? items[max(0, min(step / 2 - 1, items.count - 1))]).name)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.1), radius: 8, y: 3)
        .opacity(shown == nil ? 0 : 1)
        .offset(y: shown == nil ? -16 : 0)
        .scaleEffect(shown == nil ? 0.94 : 1)
    }
}

// MARK: - Charts

/// The net worth line draws itself, then a finger-like marker stops at a few days.
struct ChartScene: View {
    let currencyCode: CurrencyCode
    var isPlaying = true
    /// Adds the spending split under the line. Off on the paywall, to save room.
    var showsSpending = true
    @State private var step = 0

    private let values: [Double] = [31_200, 32_050, 31_700, 33_400, 34_900, 34_100, 36_300, 38_200, 37_600, 40_100, 42_900, 42_100, 45_300, 48_250]
    /// Where the marker stops, as positions along the line.
    private let stops: [Int] = [13, 13, 5, 10, 7, 13]

    private var selected: Int { stops[step] }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                ExampleNetWorthTitle()
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                RollingAmount(amount: values[selected], currencyCode: currencyCode)
                    .font(.system(.title, design: .rounded).bold())
            }

            ZStack {
                TrendArea(values: values)
                    .fill(LinearGradient(colors: [Color.rise.opacity(0.3), Color.rise.opacity(0)], startPoint: .top, endPoint: .bottom))
                    .opacity(step == 0 ? 0 : 1)
                    .animation(step == 0 ? nil : .easeIn(duration: 0.5).delay(0.7), value: step == 0)
                TrendLine(values: values)
                    .trim(from: 0, to: step == 0 ? 0 : 1)
                    .stroke(Color.rise, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                    .animation(step == 0 ? nil : .easeInOut(duration: 1), value: step == 0)
                TrendMarker(values: values, position: Double(selected))
                    .fill(Color.primary.opacity(0.35))
                    .opacity(step < 2 ? 0 : 1)
                TrendMarker(values: values, position: Double(selected), isDot: true)
                    .fill(Color.rise)
                    .opacity(step < 2 ? 0 : 1)
            }
            .frame(height: showsSpending ? 130 : 76)

            if showsSpending {
                spending
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .plays($step, count: stops.count, interval: 1.2, isPlaying: isPlaying)
        .sceneCard()
    }

    private var spending: some View {
        let parts: [(name: LocalizedStringKey, color: Color, share: CGFloat)] = [
            ("Rent", .indigo, 0.52), ("Groceries", .orange, 0.31), ("Streaming", .purple, 0.17)
        ]
        return VStack(alignment: .leading, spacing: 8) {
            Text("Spending")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            GeometryReader { proxy in
                HStack(spacing: 3) {
                    ForEach(parts.indices, id: \.self) { index in
                        Capsule()
                            .fill(parts[index].color.gradient)
                            .frame(width: step == 0 ? 0 : max(0, (proxy.size.width - 6) * parts[index].share))
                    }
                }
            }
            .frame(height: 12)
            HStack(spacing: 12) {
                ForEach(parts.indices, id: \.self) { index in
                    HStack(spacing: 4) {
                        Circle().fill(parts[index].color).frame(width: 7, height: 7)
                        Text(parts[index].name)
                    }
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
        }
    }
}

private enum Trend {
    static func point(_ position: Double, of values: [Double], in rect: CGRect) -> CGPoint {
        let low = values.min() ?? 0, high = values.max() ?? 1
        let index = min(max(Int(position), 0), values.count - 1)
        let next = min(index + 1, values.count - 1)
        let value = values[index] + (values[next] - values[index]) * (position - Double(index))
        let inset: CGFloat = 6
        return CGPoint(
            x: rect.minX + inset + (rect.width - inset * 2) * position / Double(values.count - 1),
            y: rect.maxY - inset - (rect.height - inset * 2) * (value - low) / max(high - low, 1)
        )
    }
}

private struct TrendLine: Shape {
    let values: [Double]

    func path(in rect: CGRect) -> Path {
        Path { path in
            path.addLines(values.indices.map { Trend.point(Double($0), of: values, in: rect) })
        }
    }
}

private struct TrendArea: Shape {
    let values: [Double]

    func path(in rect: CGRect) -> Path {
        let points = values.indices.map { Trend.point(Double($0), of: values, in: rect) }
        guard let first = points.first, let last = points.last else { return Path() }
        return Path { path in
            path.addLines(points)
            path.addLine(to: CGPoint(x: last.x, y: rect.maxY))
            path.addLine(to: CGPoint(x: first.x, y: rect.maxY))
            path.closeSubpath()
        }
    }
}

/// The selection line, or its dot. Follows the curve while it moves.
private struct TrendMarker: Shape {
    let values: [Double]
    var position: Double
    var isDot = false

    var animatableData: Double {
        get { position }
        set { position = newValue }
    }

    func path(in rect: CGRect) -> Path {
        // A spring can overshoot the ends.
        let point = Trend.point(min(max(position, 0), Double(values.count - 1)), of: values, in: rect)
        return isDot
            ? Path(ellipseIn: CGRect(x: point.x - 6, y: point.y - 6, width: 12, height: 12))
            : Path(CGRect(x: point.x - 0.75, y: rect.minY, width: 1.5, height: rect.height))
    }
}

// MARK: - Widgets

/// Widgets landing on a Home Screen, one after the other, then updating.
struct WidgetsScene: View {
    let currencyCode: CurrencyCode
    var isPlaying = true
    @State private var step = 0

    private let appColors: [Color] = [.blue, .orange, .pink, .teal]

    /// Steps: 0 empty, 1 to 3 a widget each, 4 and 5 new amounts.
    private var netWorth: Double { step >= 5 ? 48_790 : step == 4 ? 48_510 : 48_250 }

    var body: some View {
        VStack(spacing: 12) {
            netWorthWidget
                .landed(step >= 1)
            HStack(spacing: 12) {
                spendingWidget
                    .landed(step >= 2)
                goalWidget
                    .landed(step >= 3)
            }
            HStack {
                ForEach(appColors.indices, id: \.self) { index in
                    RoundedRectangle(cornerRadius: 12)
                        .fill(appColors[index].gradient.opacity(0.55))
                        .frame(width: 44, height: 44)
                    if index < appColors.count - 1 { Spacer() }
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 4)
        }
        .plays($step, count: 6, interval: 0.9, isPlaying: isPlaying)
        .dynamicTypeSize(...DynamicTypeSize.large)
        .padding(16)
        .background(
            LinearGradient(colors: [Color.accentColor.opacity(0.35), Color.blue.opacity(0.35)], startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 28)
        )
        .accessibilityHidden(true)
    }

    private var netWorthWidget: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Net Worth")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                RollingAmount(amount: netWorth, currencyCode: currencyCode)
                    .font(.system(.title2, design: .rounded).bold())
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            Spacer(minLength: 0)
            TrendLine(values: [3, 4, 3.6, 5, 4.7, 6.2, 7])
                .trim(from: 0, to: step >= 1 ? 1 : 0)
                .stroke(Color.rise, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                .frame(width: 96, height: 44)
        }
        .widgetTile()
    }

    private var spendingWidget: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Spending")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            RollingAmount(amount: step >= 4 ? 642 : 598, currencyCode: currencyCode)
                .font(.system(.title3, design: .rounded).bold())
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Capsule()
                .fill(Color(.tertiarySystemFill))
                .overlay(alignment: .leading) {
                    Capsule()
                        .fill(Color.orange.gradient)
                        .scaleEffect(x: step >= 4 ? 0.64 : step >= 2 ? 0.6 : 0, anchor: .leading)
                }
                .clipShape(Capsule())
                .frame(height: 8)
        }
        .frame(maxHeight: .infinity)
        .widgetTile()
    }

    private var goalWidget: some View {
        let progress = step >= 4 ? 0.78 : step >= 3 ? 0.72 : 0
        return HStack(spacing: 10) {
            ZStack {
                Circle().stroke(Color(.tertiarySystemFill), lineWidth: 7)
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(Color.accentColor, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Image(systemName: "target")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.accentColor)
            }
            .frame(width: 48, height: 48)
            VStack(alignment: .leading, spacing: 2) {
                Text("Goal")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(progress, format: .percent.precision(.fractionLength(0)))
                    .font(.system(.headline, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText(value: progress))
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
        }
        .frame(maxHeight: .infinity)
        .widgetTile()
    }
}

private extension View {
    func widgetTile() -> some View {
        self
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 20))
    }

    func landed(_ isLanded: Bool) -> some View {
        self
            .opacity(isLanded ? 1 : 0)
            .scaleEffect(isLanded ? 1 : 0.7)
            .offset(y: isLanded ? 0 : -20)
    }
}

#Preview {
    ScrollView {
        VStack(spacing: 20) {
            NetWorthScene(currencyCode: .eur)
            AutoLogScene(currencyCode: .eur)
            RecurringScene(currencyCode: .eur)
            ChartScene(currencyCode: .eur)
            WidgetsScene(currencyCode: .eur)
        }
        .padding(24)
    }
}
