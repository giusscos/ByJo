//
//  AssetOperation.swift
//  ByJo
//
//  Created by Giuseppe Cosenza on 04/11/24.
//

import Foundation
import SwiftData
import UserNotifications

@Model
final class AssetOperation {
    var id: UUID = UUID()
    var name: String = ""
    var date: Date = Date()
    var amount: Decimal = 0
    var note: String = ""
    var frequency: RecurrenceFrequency = RecurrenceFrequency.single

    var asset: Asset?
    var category: CategoryOperation?

    var swapId: UUID? = nil
    var seriesId: UUID? = nil
    @Relationship(deleteRule: .cascade, inverse: \OperationSplit.operation) var splits: [OperationSplit]?

    init(
        id: UUID = UUID(),
        name: String = "",
        date: Date = .now,
        amount: Decimal = 0,
        asset: Asset? = nil,
        category: CategoryOperation? = nil,
        note: String = "",
        frequency: RecurrenceFrequency = RecurrenceFrequency.single,
        swapId: UUID? = nil,
        seriesId: UUID? = nil
    ) {
        self.id = id
        self.name = name
        self.date = date
        self.amount = amount
        self.asset = asset
        self.category = category
        self.note = note
        self.frequency = frequency
        self.swapId = swapId
        self.seriesId = seriesId
    }
}

extension AssetOperation {
    /// A change in what an asset is worth, not money earned or spent. Left out of income and spending figures.
    var isValueUpdate: Bool { category?.isValueUpdate ?? false }

    /// Money earned or spent. Swaps only move money between the user's own assets.
    var isCashFlow: Bool { swapId == nil && !isValueUpdate }
}

struct OperationByDate: Identifiable {
    var date: Date
    var operations: [AssetOperation]

    var id: Date { date }
}

enum OperationType: String, Codable, CaseIterable {
    case inflow = "Inflow"
    case outflow = "Outflow"

    var displayName: String {
        NSLocalizedString(rawValue, comment: "")
    }
}

enum RecurrenceFrequency: String, Codable, CaseIterable {
    case single = "Single"
    case daily = "Daily"
    case weekly = "Weekly"
    case monthly = "Monthly"
    case yearly = "Yearly"

    var displayName: String {
        NSLocalizedString(rawValue, comment: "")
    }

    var dateComponents: DateComponents {
        switch self {
        case .single: return DateComponents()
        case .daily: return DateComponents(day: 1)
        case .weekly: return DateComponents(day: 7)
        case .monthly: return DateComponents(month: 1)
        case .yearly: return DateComponents(year: 1)
        }
    }

    func nextPaymentDate(from date: Date) -> Date? {
        guard self != .single else { return nil }
        return Calendar.current.date(byAdding: dateComponents, to: date)
    }

    // How many future notifications to pre-schedule per series
    var notificationCount: Int {
        switch self {
        case .single:  return 0
        case .daily:   return 30
        case .weekly:  return 26
        case .monthly: return 12
        case .yearly:  return 5
        }
    }
}

// Schedules N future local notifications for a recurring series, replacing any
// previously scheduled ones for that seriesId. Safe to call on create and edit.
func scheduleRecurringNotifications(
    seriesId: UUID,
    name: String,
    amount: Decimal,
    startingFrom date: Date,
    frequency: RecurrenceFrequency,
    currencyCode: CurrencyCode
) {
    cancelRecurringNotifications(seriesId: seriesId)
    guard frequency != .single else { return }

    let content = UNMutableNotificationContent()
    content.title = NSLocalizedString("Recurring operation", comment: "")
    content.subtitle = "\(name) \(amount.formatted(.currency(code: currencyCode.rawValue)))"
    content.badge = NSNumber(value: 1)
    content.sound = .default

    let now = Date()
    var currentDate = date

    // Fast-forward to just before the first future occurrence
    while let candidate = frequency.nextPaymentDate(from: currentDate), candidate <= now {
        currentDate = candidate
    }

    let center = UNUserNotificationCenter.current()
    let maxCount = frequency.notificationCount
    var scheduled = 0

    while scheduled < maxCount, let nextDate = frequency.nextPaymentDate(from: currentDate) {
        currentDate = nextDate
        let triggerDate = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: nextDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: triggerDate, repeats: false)
        let request = UNNotificationRequest(
            identifier: "\(seriesId.uuidString)-\(scheduled)",
            content: content,
            trigger: trigger
        )
        center.add(request)
        scheduled += 1
    }
}

// Removes all pending notifications for a recurring series.
func cancelRecurringNotifications(seriesId: UUID) {
    let identifiers = (0..<64).map { "\(seriesId.uuidString)-\($0)" }
    UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: identifiers)
}

enum DateRangeOption: Identifiable, Hashable {
    case week
    case month
    case threeMonths
    case sixMonths
    case year
    case all

    var id: String { label }

    var label: String {
        switch self {
        case .week: return "1W"
        case .month: return "1M"
        case .threeMonths: return "3M"
        case .sixMonths: return "6M"
        case .year: return "1Y"
        case .all: return "All"
        }
    }

    /// The current calendar period, through the last second of its last day.
    var dateRange: (startDate: Date, endDate: Date) {
        let calendar = Calendar.current
        let now = Date()

        switch self {
        case .week:
            let startOfWeek = calendar.date(from: calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: now))!
            let endOfWeek = calendar.date(byAdding: DateComponents(day: 7, second: -1), to: startOfWeek)!
            return (startOfWeek, endOfWeek)

        case .month:
            let startOfMonth = calendar.date(from: calendar.dateComponents([.year, .month], from: now))!
            let endOfMonth = calendar.date(byAdding: DateComponents(month: 1, second: -1), to: startOfMonth)!
            return (startOfMonth, endOfMonth)

        case .threeMonths:
            let startOfQuarter = calendar.date(from: DateComponents(year: calendar.component(.year, from: now), month: ((calendar.component(.month, from: now) - 1) / 3) * 3 + 1))!
            let endOfQuarter = calendar.date(byAdding: DateComponents(month: 3, second: -1), to: startOfQuarter)!
            return (startOfQuarter, endOfQuarter)

        case .sixMonths:
            let startOfHalfYear = calendar.date(from: DateComponents(year: calendar.component(.year, from: now), month: ((calendar.component(.month, from: now) - 1) / 6) * 6 + 1))!
            let endOfHalfYear = calendar.date(byAdding: DateComponents(month: 6, second: -1), to: startOfHalfYear)!
            return (startOfHalfYear, endOfHalfYear)

        case .year:
            let startOfYear = calendar.date(from: calendar.dateComponents([.year], from: now))!
            let endOfYear = calendar.date(byAdding: DateComponents(year: 1, second: -1), to: startOfYear)!
            return (startOfYear, endOfYear)

        case .all:
            return (Date.distantPast, Date.distantFuture)
        }
    }

    /// Rolling lookback from now (e.g. last 30 days for `.month`), for trend charts labeled 1W/1M/…
    var rollingStartDate: Date {
        let calendar = Calendar.current
        let now = Date()
        switch self {
        case .week:        return calendar.date(byAdding: .day, value: -7, to: now) ?? now
        case .month:       return calendar.date(byAdding: .month, value: -1, to: now) ?? now
        case .threeMonths: return calendar.date(byAdding: .month, value: -3, to: now) ?? now
        case .sixMonths:   return calendar.date(byAdding: .month, value: -6, to: now) ?? now
        case .year:        return calendar.date(byAdding: .year, value: -1, to: now) ?? now
        case .all:         return Date.distantPast
        }
    }

    var previousRange: (startDate: Date, endDate: Date) {
        let calendar = Calendar.current
        let now = Date()

        switch self {
        case .week:
            let startOfCurrentWeek = calendar.date(from: calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: now))!
            let startOfPreviousWeek = calendar.date(byAdding: .day, value: -7, to: startOfCurrentWeek)!
            let endOfPreviousWeek = calendar.date(byAdding: DateComponents(day: 7, second: -1), to: startOfPreviousWeek)!
            return (startOfPreviousWeek, endOfPreviousWeek)

        case .month:
            let startOfCurrentMonth = calendar.date(from: calendar.dateComponents([.year, .month], from: now))!
            let startOfPreviousMonth = calendar.date(byAdding: .month, value: -1, to: startOfCurrentMonth)!
            let endOfPreviousMonth = calendar.date(byAdding: DateComponents(month: 1, second: -1), to: startOfPreviousMonth)!
            return (startOfPreviousMonth, endOfPreviousMonth)

        case .threeMonths:
            let currentQuarter = (calendar.component(.month, from: now) - 1) / 3
            let startOfCurrentQuarter = calendar.date(from: DateComponents(year: calendar.component(.year, from: now), month: currentQuarter * 3 + 1))!
            let startOfPreviousQuarter = calendar.date(byAdding: .month, value: -3, to: startOfCurrentQuarter)!
            let endOfPreviousQuarter = calendar.date(byAdding: DateComponents(month: 3, second: -1), to: startOfPreviousQuarter)!
            return (startOfPreviousQuarter, endOfPreviousQuarter)

        case .sixMonths:
            let currentHalfYear = (calendar.component(.month, from: now) - 1) / 6
            let startOfCurrentHalfYear = calendar.date(from: DateComponents(year: calendar.component(.year, from: now), month: currentHalfYear * 6 + 1))!
            let startOfPreviousHalfYear = calendar.date(byAdding: .month, value: -6, to: startOfCurrentHalfYear)!
            let endOfPreviousHalfYear = calendar.date(byAdding: DateComponents(month: 6, second: -1), to: startOfPreviousHalfYear)!
            return (startOfPreviousHalfYear, endOfPreviousHalfYear)

        case .year:
            let startOfCurrentYear = calendar.date(from: calendar.dateComponents([.year], from: now))!
            let startOfPreviousYear = calendar.date(byAdding: .year, value: -1, to: startOfCurrentYear)!
            let endOfPreviousYear = calendar.date(byAdding: DateComponents(year: 1, second: -1), to: startOfPreviousYear)!
            return (startOfPreviousYear, endOfPreviousYear)

        case .all:
            return (Date.distantPast, Date.distantFuture)
        }
    }

    static func availableRanges(for operations: [AssetOperation], maxOptions: Int = 6) -> [DateRangeOption] {
        guard !operations.isEmpty else { return [.all] }

        let calendar = Calendar.current
        let now = Date()
        let oldestDate = operations.map { $0.date }.min() ?? now
        let timeSpan = calendar.dateComponents([.day], from: oldestDate, to: now).day ?? 0

        var ranges: [DateRangeOption] = [.all]

        if timeSpan >= 7 { ranges.append(.week) }
        if timeSpan >= 30 { ranges.append(.month) }
        if timeSpan >= 90 { ranges.append(.threeMonths) }
        if timeSpan >= 180 { ranges.append(.sixMonths) }
        if timeSpan >= 365 { ranges.append(.year) }

        if ranges.count > maxOptions {
            ranges = Array(ranges.prefix(maxOptions))
        }

        return ranges
    }
}
