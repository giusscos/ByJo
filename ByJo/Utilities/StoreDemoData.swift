//
//  StoreDemoData.swift
//  ByJo
//

#if DEBUG
import Foundation
import SwiftData

/// Sample data for the App Store screenshots (`-seedStoreDemo` on an empty store): a year of
/// history that moves, a balanced allocation, goals under way, and no third-party brand names.
enum StoreDemoData {
    static func generate(in context: ModelContext) {
        let calendar = Calendar.current
        let now = Date()

        func daysAgo(_ days: Int, hour: Int = 9, minute: Int = 0) -> Date {
            let day = calendar.date(byAdding: .day, value: -days, to: now) ?? now
            let date = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
            return min(date, now)
        }
        /// Nil for days of the current month that haven't come yet.
        func date(monthsBack: Int, day: Int, hour: Int = 9) -> Date? {
            var parts = calendar.dateComponents([.year, .month], from: now)
            parts.month = (parts.month ?? 1) - monthsBack
            parts.day = day
            parts.hour = hour
            guard let date = calendar.date(from: parts), date <= now else { return nil }
            return date
        }

        func category(_ name: String, budget: Decimal = 0) -> CategoryOperation {
            let category = CategoryOperation(name: name)
            category.monthlyBudget = budget
            context.insert(category)
            return category
        }
        let salary = category("Salary"), transfers = category("Transfers")
        let groceries = category("Groceries", budget: 520), dining = category("Dining Out", budget: 260)
        let home = category("Home", budget: 700), bills = category("Bills", budget: 200), transport = category("Transport", budget: 140)
        let shopping = category("Shopping", budget: 300), health = category("Health", budget: 120)
        let fun = category("Entertainment", budget: 120), valueUpdate = category("Value update")

        func asset(_ name: String, _ type: AssetType, _ balance: Decimal) -> Asset {
            let asset = Asset(name: name, type: type, initialBalance: balance)
            asset.timestamp = daysAgo(400)
            context.insert(asset)
            return asset
        }
        let checking = asset("Checking", .bankAccount, 2_150)
        let savings = asset("Savings", .savingsAccount, 5_200)
        let travel = asset("Travel Fund", .savingsAccount, 0)
        let funds = asset("Index Funds", .etfs, 14_600)
        let pension = asset("Pension", .pensionFund, 12_300)
        let bitcoin = asset("Bitcoin", .crypto, 2_400)
        let apartment = asset("Apartment", .primaryResidence, 196_000)
        let mortgage = asset("Mortgage", .mortgage, -178_000)

        func add(_ name: String, _ date: Date?, _ amount: Decimal, _ asset: Asset, _ category: CategoryOperation,
                 _ frequency: RecurrenceFrequency = .single, swap: UUID? = nil) {
            guard let date else { return }
            context.insert(AssetOperation(
                name: name, date: date, amount: amount, asset: asset, category: category,
                frequency: frequency, swapId: swap, seriesId: frequency == .single ? nil : UUID()
            ))
        }
        func move(_ name: String, _ date: Date?, _ amount: Decimal, to asset: Asset) {
            let id = UUID()
            add(name, date, -amount, checking, transfers, swap: id)
            add(name, date, amount, asset, transfers, swap: id)
        }

        // A year of months. The current one is spent a little more carefully.
        for back in 0...12 {
            let wave = Decimal((back * 37) % 70)
            let frequency: RecurrenceFrequency = back == 0 ? .monthly : .single
            add("Salary", date(monthsBack: back, day: 1), 4_850, checking, salary, frequency)
            move("Home Loan", date(monthsBack: back, day: 2), 950, to: mortgage)
            move("To Savings", date(monthsBack: back, day: 2), 650, to: savings)
            move("To Travel Fund", date(monthsBack: back, day: 2), 285, to: travel)
            move("Monthly Investment", date(monthsBack: back, day: 3), 600, to: funds)
            add("Loan Interest", date(monthsBack: back, day: 2), -540, checking, home, frequency)
            add("Home Insurance", date(monthsBack: back, day: 3), -86, checking, home, frequency)
            add("Electricity", date(monthsBack: back, day: 4), -(78 + wave / 3).rounded, checking, bills, frequency)
            add("Internet", date(monthsBack: back, day: 5), -35, checking, bills, frequency)
            add("Phone Plan", date(monthsBack: back, day: 6), -18, checking, bills, frequency)
            add("Gym", date(monthsBack: back, day: 7), -42, checking, health, frequency)
            add("Streaming", date(monthsBack: back, day: 8), -13, checking, fun, frequency)
            guard back > 0 else { continue }
            for (week, day) in [6, 13, 20, 27].enumerated() {
                add("Groceries", date(monthsBack: back, day: day), -(96 + Decimal(week * 9) + wave / 5).rounded, checking, groceries)
            }
            add("Dinner Out", date(monthsBack: back, day: 11), -(74 + wave / 2).rounded, checking, dining)
            add("Lunch", date(monthsBack: back, day: 18), -(38 + wave / 4).rounded, checking, dining)
            add("Train Pass", date(monthsBack: back, day: 9), -64, checking, transport)
            add("Clothes", date(monthsBack: back, day: 16), -(130 + wave * 2).rounded, checking, shopping)
            add("Pharmacy", date(monthsBack: back, day: 22), -(19 + wave / 5).rounded, checking, health)
            add("Concert", date(monthsBack: back, day: 24), -(45 + wave / 3).rounded, checking, fun)
        }

        // The last days, one by one: this is the list people see.
        add("Coffee Shop", daysAgo(0, hour: 8, minute: 42), -4.50, checking, dining)
        add("Groceries", daysAgo(1, hour: 18, minute: 10), -86.40, checking, groceries)
        add("Train Ticket", daysAgo(1, hour: 9, minute: 5), -22, checking, transport)
        add("Dinner with Friends", daysAgo(2, hour: 21, minute: 15), -58, checking, dining)
        add("Bookstore", daysAgo(3, hour: 17, minute: 30), -31.90, checking, shopping)
        add("Sold Old Camera", daysAgo(3, hour: 12, minute: 20), 240, checking, shopping)
        add("Groceries", daysAgo(5, hour: 18, minute: 45), -92.15, checking, groceries)
        add("New Shoes", daysAgo(6, hour: 16, minute: 0), -119, checking, shopping)
        add("Cinema", daysAgo(8, hour: 20, minute: 30), -24, checking, fun)
        add("Groceries", daysAgo(9, hour: 19, minute: 0), -104.30, checking, groceries)
        add("Lunch", daysAgo(10, hour: 13, minute: 0), -18.50, checking, dining)
        add("Pharmacy", daysAgo(12, hour: 11, minute: 0), -21.70, checking, health)
        add("Dentist", daysAgo(13, hour: 10, minute: 0), -165, checking, health)
        add("Train Pass", daysAgo(14, hour: 9, minute: 0), -64, checking, transport)

        // Markets: a rising year with believable dips.
        for week in stride(from: 52, through: 0, by: -1) {
            let step = Double(52 - week)
            func swing(_ size: Double, _ speed: Double, _ drift: Double) -> Decimal {
                Decimal(drift + size * sin(step * speed) + size * 0.6 * cos(step * speed * 2.7)).rounded
            }
            let day = daysAgo(week * 7, hour: 8)
            add("Value update", day, swing(720, 0.62, 340), funds, valueUpdate)
            add("Value update", day, swing(210, 0.85, 62), bitcoin, valueUpdate)
            if week.isMultiple(of: 4) {
                add("Value update", day, swing(260, 0.9, 940), pension, valueUpdate)
                add("Value update", day, swing(150, 0.7, 950), apartment, valueUpdate)
            }
        }

        [
            Goal(title: "Trip to Japan", startingAmount: 0, targetAmount: 5_000,
                 dueDate: calendar.date(byAdding: .month, value: 5, to: now), asset: travel),
            Goal(title: "Emergency Fund", startingAmount: 0, targetAmount: 18_000,
                 dueDate: calendar.date(byAdding: .month, value: 9, to: now), asset: savings),
            Goal(title: "First 50K Invested", startingAmount: 0, targetAmount: 50_000,
                 dueDate: calendar.date(byAdding: .month, value: 14, to: now), asset: funds)
        ].forEach { context.insert($0) }

        try? context.save()
    }
}

private extension Decimal {
    var rounded: Decimal {
        var value = self, result = Decimal()
        NSDecimalRound(&result, &value, 0, .plain)
        return result
    }
}
#endif
