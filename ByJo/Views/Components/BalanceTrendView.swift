//
//  BalanceTrendView.swift
//  ByJo
//
//  A balance over time: the current value, the change over the period and a line chart.
//  Selecting a point on the chart shows its value and date in place of the current ones.
//

import Charts
import SwiftUI

struct BalancePoint: Identifiable {
    let date: Date
    let value: Double
    var isForecast: Bool = false

    var id: Date { date }
}

struct BalanceTrendView<Accessory: View>: View {
    @AppStorage("currencyCode") private var currencyCode: CurrencyCode = .usd
    @AppStorage("compactNumber") private var compactNumber: Bool = true

    let title: LocalizedStringKey
    /// Oldest first; the last one is now.
    let points: [BalancePoint]
    var forecast: [BalancePoint] = []
    @Binding var selectedRange: DateRangeOption
    /// Shown under the timeframe picker.
    @ViewBuilder var accessory: () -> Accessory

    @State private var selectedDate: Date?

    private let rangeOptions: [DateRangeOption] = [.week, .month, .threeMonths, .sixMonths, .year, .all]

    private var selected: BalancePoint? {
        guard let selectedDate else { return nil }
        return points.first { $0.date == selectedDate } ?? forecast.first { $0.date == selectedDate }
    }

    private var currentValue: Double { points.last?.value ?? 0 }
    private var delta: Double { (points.first?.value).map { currentValue - $0 } ?? 0 }
    private var lineColor: Color { .trend(up: delta >= 0) }

    /// Compact for the overview, exact for a point the user picked.
    private func currency(exact: Bool) -> FloatingPointFormatStyle<Double>.Currency {
        let style = FloatingPointFormatStyle<Double>.Currency(code: currencyCode.rawValue)
        return compactNumber && !exact ? style.notation(.compactName) : style
    }

    private func dateText(_ point: BalancePoint) -> String {
        point.isForecast
            ? String(format: NSLocalizedString("Forecast, %@", comment: "VoiceOver: projected chart point"), point.date.formatted(.dateTime.month().year()))
            : point.date.formatted(.dateTime.day().month().year())
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            AdaptiveStack(verticalAlignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.headline)
                        .foregroundStyle(.secondary)

                    Text(selected?.value ?? currentValue, format: currency(exact: selected != nil))
                        .font(.title2)
                        .fontWeight(.bold)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .contentTransition(.numericText(value: compactNumber ? 0 : 1))

                    if let selected {
                        Text(dateText(selected))
                            .font(.caption)
                            .fontWeight(.semibold)
                            .foregroundStyle(.secondary)
                    } else if points.count > 1 {
                        change
                    }
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 6) {
                    Picker("Timeframe", selection: $selectedRange) {
                        ForEach(rangeOptions, id: \.self) { option in
                            Text(option.label).tag(option)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)

                    accessory()
                }
            }

            if points.count > 1 {
                chart
            }
        }
        .onChange(of: selectedRange) { selectedDate = nil }
    }

    private var change: some View {
        HStack(spacing: 3) {
            Image(systemName: delta >= 0 ? "arrow.up" : "arrow.down")
            Text(abs(delta), format: currency(exact: false))
                .contentTransition(.numericText(value: compactNumber ? 0 : 1))
        }
        .font(.caption)
        .fontWeight(.semibold)
        .foregroundStyle(lineColor)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(String(format: NSLocalizedString(delta >= 0 ? "Up %@" : "Down %@", comment: "VoiceOver: change over the period"), abs(delta).accessibilityCurrency(currencyCode))))
    }

    private var chart: some View {
        Chart {
            ForEach(points) { point in
                AreaMark(
                    x: .value("Date", point.date),
                    y: .value("Balance", point.value)
                )
                .foregroundStyle(.linearGradient(
                    colors: [lineColor.opacity(0.25), lineColor.opacity(0.0)],
                    startPoint: .top, endPoint: .bottom
                ))
                .interpolationMethod(.monotone)
                .accessibilityHidden(true)

                LineMark(
                    x: .value("Date", point.date),
                    y: .value("Balance", point.value),
                    series: .value("Series", "history")
                )
                .foregroundStyle(lineColor)
                .lineStyle(StrokeStyle(lineWidth: 2))
                .interpolationMethod(.monotone)
                .accessibilityLabel(Text(point.date, format: .dateTime.day().month().year()))
                .accessibilityValue(Text(point.value.accessibilityCurrency(currencyCode)))
            }

            ForEach(forecast) { point in
                LineMark(
                    x: .value("Date", point.date),
                    y: .value("Balance", point.value),
                    series: .value("Series", "forecast")
                )
                .foregroundStyle(lineColor.opacity(0.5))
                .lineStyle(StrokeStyle(lineWidth: 2, dash: [5, 3]))
                .interpolationMethod(.monotone)
                .accessibilityLabel(Text(dateText(point)))
                .accessibilityValue(Text(point.value.accessibilityCurrency(currencyCode)))
            }

            if let selected {
                RuleMark(x: .value("Date", selected.date))
                    .foregroundStyle(Color.secondary.opacity(0.5))
                    .lineStyle(StrokeStyle(lineWidth: 1))
                    .accessibilityHidden(true)

                PointMark(
                    x: .value("Date", selected.date),
                    y: .value("Balance", selected.value)
                )
                .foregroundStyle(lineColor)
                .symbolSize(70)
                .accessibilityHidden(true)
            }
        }
        .chartYScale(domain: .automatic(includesZero: false))
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 4)) { value in
                if let date = value.as(Date.self) {
                    AxisValueLabel {
                        Text(date, format: selectedRange == .week
                             ? .dateTime.weekday(.abbreviated)
                             : .dateTime.month(.abbreviated).day())
                            .font(.caption2)
                    }
                }
                AxisGridLine().foregroundStyle(Color.secondary.opacity(0.15))
            }
        }
        .chartYAxis {
            AxisMarks { value in
                AxisValueLabel {
                    if let d = value.as(Double.self) {
                        Text(d, format: currency(exact: false))
                            .font(.caption2)
                            .contentTransition(.numericText(value: compactNumber ? 0 : 1))
                    }
                }
                AxisGridLine().foregroundStyle(Color.secondary.opacity(0.15))
            }
        }
        // Axis labels overlap past this size; the header shows the values at full size.
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .chartSelection($selectedDate) { proxy, location in
            guard let date = proxy.value(atX: location.x, as: Date.self) else { return nil }
            return (points + forecast.dropFirst())
                .min { abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date)) }?
                .date
        }
        .frame(height: 160)
        .accessibilityLabel(Text(title))
    }
}

extension BalanceTrendView where Accessory == EmptyView {
    init(title: LocalizedStringKey, points: [BalancePoint], selectedRange: Binding<DateRangeOption>) {
        self.init(title: title, points: points, selectedRange: selectedRange) { EmptyView() }
    }
}
