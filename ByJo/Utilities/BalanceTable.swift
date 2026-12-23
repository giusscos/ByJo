//
//  BalanceTable.swift
//  ByJo
//
//  Reads a net worth spreadsheet: balances over time, not transactions.
//

import Foundation

/// Balances read from a spreadsheet exported as CSV, one series per account.
///
/// Three common layouts are recognized on their own:
/// - one row per date and one column per account (`Date, Checking, Savings, …`)
/// - one row per account and one column per date (`Account, Jan 2025, Feb 2025, …`)
/// - one row per date and account (`Date, Account, Balance`)
struct BalanceTable {
    struct Point: Equatable {
        let date: Date
        let value: Decimal
    }

    struct Series: Identifiable {
        let id: Int
        let name: String
        /// Oldest first, one per day, none in the future.
        let points: [Point]
        /// A sum of other columns, like "Total" or "Net worth": importing it would count money twice.
        var isTotal: Bool
    }

    enum ReadError: Error {
        case noDates
        case noBalances
    }

    let series: [Series]
    let firstDate: Date
    let lastDate: Date
    /// Dates after today (forecasts) are left out.
    let skippedFutureDates: Int

    init(rows allRows: [[String]], locale: Locale = .current, now: Date = .now) throws {
        // Titles and blank lines above the header have at most one filled cell.
        let rows = allRows
            .map { $0.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) } }
            .drop { $0.filter { !$0.isEmpty }.count < 2 }
            .filter { $0.contains { !$0.isEmpty } }
        guard let header = rows.first, rows.count > 1 else { throw ReadError.noDates }
        let body = Array(rows.dropFirst())

        func cell(_ row: [String], _ column: Int) -> String {
            column < row.count ? row[column] : ""
        }

        var values: [(name: String, date: Date, text: String)] = []

        if let dates = BalanceDateReader(texts: Array(header.dropFirst()), minimum: 2, locale: locale) {
            for row in body {
                for column in 1..<header.count {
                    guard let date = dates.date(from: header[column]) else { continue }
                    values.append((cell(row, 0), date, cell(row, column)))
                }
            }
        } else {
            let columns = Array(header.indices)
            func column(_ index: Int) -> [String] { body.map { cell($0, index) } }

            // A column of plain numbers can look like years, so years are the last resort.
            var found: (index: Int, reader: BalanceDateReader)?
            for allowsYears in [false, true] where found == nil {
                for index in columns {
                    if let reader = BalanceDateReader(texts: column(index), minimum: 1, allowsYears: allowsYears, locale: locale) {
                        found = (index, reader)
                        break
                    }
                }
            }
            guard let found else { throw ReadError.noDates }

            let others = columns.filter { $0 != found.index }
            func isNumeric(_ index: Int) -> Bool {
                // Accounting formats show an empty balance as "-".
                let filled = column(index).filter { $0.contains { $0.isLetter || $0.isNumber } && !["n/a", "#n/a"].contains($0.lowercased()) }
                return filled.filter { BalanceAmountReader.isAmount($0) }.count * 2 > filled.count
            }
            let numeric = others.filter(isNumeric)
            let texts = others.filter { index in !isNumeric(index) && column(index).contains { !$0.isEmpty } }
            let days = column(found.index).compactMap(found.reader.date)
            let repeatsDates = Set(days).count < days.count

            if repeatsDates, let nameColumn = texts.first, let firstNumeric = numeric.first {
                let words = ["balance", "value", "saldo", "solde", "valor", "valore", "wert", "waarde", "残高", "余额", "餘額", "الرصيد"]
                let valueColumn = numeric.first { index in words.contains { header[index].lowercased().contains($0) } } ?? firstNumeric
                for row in body {
                    guard let date = found.reader.date(from: cell(row, found.index)) else { continue }
                    values.append((cell(row, nameColumn), date, cell(row, valueColumn)))
                }
            } else {
                for row in body {
                    guard let date = found.reader.date(from: cell(row, found.index)) else { continue }
                    for index in numeric {
                        values.append((header[index], date, cell(row, index)))
                    }
                }
            }
        }

        let amounts = BalanceAmountReader(texts: values.map(\.text))
        let today = Calendar.current.startOfDay(for: now)

        var order: [String] = []
        var byName: [String: [Date: Decimal]] = [:]
        var futureDates: Set<Date> = []

        for value in values where !value.name.isEmpty {
            // Before reading the amount, so an account that starts later keeps its place.
            if byName[value.name] == nil {
                order.append(value.name)
                byName[value.name] = [:]
            }
            guard let amount = amounts.amount(from: value.text) else { continue }
            guard value.date <= today else {
                // The month in progress counts as today.
                if let month = Calendar.current.dateInterval(of: .month, for: today),
                   month.contains(value.date), Calendar.current.isLastDayOfMonth(value.date) {
                    byName[value.name, default: [:]][today] = amount
                } else {
                    futureDates.insert(value.date)
                }
                continue
            }
            byName[value.name, default: [:]][value.date] = amount
        }

        order.removeAll { byName[$0]?.isEmpty != false }

        var series = order.enumerated().map { index, name in
            Series(
                id: index,
                name: name,
                points: (byName[name] ?? [:]).map { Point(date: $0.key, value: $0.value) }.sorted { $0.date < $1.date },
                isTotal: false
            )
        }
        let totals = Self.totals(in: series)
        for index in series.indices { series[index].isTotal = totals.contains(series[index].id) }

        let dates = series.flatMap(\.points).map(\.date)
        guard let first = dates.min(), let last = dates.max() else { throw ReadError.noBalances }

        self.series = series
        firstDate = first
        lastDate = last
        skippedFutureDates = futureDates.count
    }

    // MARK: Totals

    /// Whole names only: "Total Stock Market" is a fund, not a total.
    private static let totalNames: Set<String> = [
        "total", "totals", "grand total", "sum", "net worth", "networth", "total net worth", "total assets",
        "total liabilities", "total debts", "change", "difference",
        "totale", "somma", "patrimonio", "patrimonio netto", "totale attività", "totale passività",
        "suma", "patrimonio neto", "total activos", "total pasivos",
        "somme", "patrimoine", "patrimoine net", "valeur nette", "total des actifs",
        "gesamt", "summe", "gesamtvermögen", "nettovermögen", "vermögen",
        "totaal", "vermogen", "nettovermogen", "netto vermogen",
        "soma", "património", "patrimônio", "património líquido", "patrimônio líquido",
        "合計", "総計", "純資産", "总计", "合计", "总额", "净资产", "總計", "總額", "淨資產", "淨值", "净值",
        "المجموع", "الإجمالي", "صافي الثروة"
    ]

    private static func totals(in series: [Series]) -> Set<Int> {
        guard series.count > 1 else { return [] }
        var result = Set(series.filter { totalNames.contains($0.name.lowercased()) }.map(\.id))

        // Also a column that always equals the sum of the others, whatever its name.
        let parts = series.filter { !result.contains($0.id) }
        if parts.count > 2 {
            let maps = Dictionary(uniqueKeysWithValues: parts.map { part in
                (part.id, Dictionary(uniqueKeysWithValues: part.points.map { ($0.date, $0.value) }))
            })
            for part in parts where part.points.count > 1 {
                let isSum = part.points.allSatisfy { point in
                    let sum = parts.reduce(Decimal(0)) { $1.id == part.id ? $0 : $0 + (maps[$1.id]?[point.date] ?? 0) }
                    return point.value != 0 && abs(sum - point.value) < 1
                }
                if isSum { result.insert(part.id); break }
            }
        }
        // A table with nothing but a total is still worth importing.
        return result.count == series.count ? [] : result
    }
}

private extension Calendar {
    func isLastDayOfMonth(_ date: Date) -> Bool {
        guard let next = self.date(byAdding: .day, value: 1, to: date) else { return false }
        return component(.month, from: next) != component(.month, from: date)
    }
}

// MARK: - Dates

/// Reads a whole row or column of dates with one format, so 01/02 and 13/02 can't be
/// read as January 2 and February 13 in the same file.
struct BalanceDateReader {
    private enum Precision { case day, month, year }

    private let formatter: DateFormatter
    private let precision: Precision

    /// Nil unless one format reads most of the filled cells, and at least `minimum` of them.
    init?(texts: [String], minimum: Int, allowsYears: Bool = true, locale: Locale) {
        let filled = texts.filter { !$0.isEmpty }
        guard filled.count >= minimum, !filled.isEmpty else { return nil }

        var best: (reader: BalanceDateReader, count: Int)?
        for (format, precision) in Self.formats(for: locale) where allowsYears || precision != .year {
            // Month names in English, then in the user's language.
            let named = format.contains("MMM")
            for formatLocale in named ? [Locale(identifier: "en_US_POSIX"), locale] : [Locale(identifier: "en_US_POSIX")] {
                let reader = BalanceDateReader(format: format, precision: precision, locale: formatLocale)
                // Most formats fail on the first cells: only read the whole column with the others.
                guard filled.prefix(30).contains(where: { reader.date(from: $0) != nil }) else { continue }
                let count = filled.filter { reader.date(from: $0) != nil }.count
                if count > (best?.count ?? 0) { best = (reader, count) }
            }
            if best?.count == filled.count { break }
        }
        guard let best, best.count >= minimum, best.count * 2 > filled.count else { return nil }
        self = best.reader
    }

    private init(format: String, precision: Precision, locale: Locale) {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = locale
        formatter.isLenient = false
        formatter.dateFormat = format
        self.formatter = formatter
        self.precision = precision
    }

    /// The start of the day the balance belongs to: the last day for a month or a year.
    func date(from text: String) -> Date? {
        let text = text.asciiDigits
        guard text.contains(where: \.isNumber), let date = formatter.date(from: text) else { return nil }
        let calendar = Calendar(identifier: .gregorian)
        // "yyyy" also reads "25" as the year 25.
        guard (1950...2100).contains(calendar.component(.year, from: date)) else { return nil }
        let unit: Calendar.Component
        switch precision {
        case .day: return calendar.startOfDay(for: date)
        case .month: unit = .month
        case .year: unit = .year
        }
        guard let end = calendar.dateInterval(of: unit, for: date)?.end,
              let last = calendar.date(byAdding: .day, value: -1, to: end) else { return nil }
        return calendar.startOfDay(for: last)
    }

    private static func formats(for locale: Locale) -> [(String, Precision)] {
        let template = DateFormatter.dateFormat(fromTemplate: "dM", options: 0, locale: locale) ?? "d/M"
        let monthFirst = (template.firstIndex(of: "M") ?? template.endIndex) < (template.firstIndex(of: "d") ?? template.endIndex)

        var result: [(String, Precision)] = [
            ("yyyy-MM-dd", .day), ("yyyy/MM/dd", .day), ("yyyy.MM.dd", .day),
            ("yyyy-MM-dd HH:mm:ss", .day), ("yyyy-MM-dd'T'HH:mm:ssZZZZZ", .day), ("yyyy年M月d日", .day)
        ]
        for year in ["yyyy", "yy"] {
            for separator in ["/", ".", "-"] {
                let dayFirst = "dd\(separator)MM\(separator)\(year)"
                let american = "MM\(separator)dd\(separator)\(year)"
                result += monthFirst ? [(american, .day), (dayFirst, .day)] : [(dayFirst, .day), (american, .day)]
            }
        }
        result += [
            ("d MMM yyyy", .day), ("d MMMM yyyy", .day), ("d-MMM-yyyy", .day), ("d-MMM-yy", .day),
            ("MMM d, yyyy", .day), ("MMMM d, yyyy", .day),
            ("MMM yyyy", .month), ("MMMM yyyy", .month), ("MMM-yyyy", .month),
            ("MMM yy", .month), ("MMM-yy", .month), ("MMM ''yy", .month),
            ("yyyy-MM", .month), ("yyyy/MM", .month), ("MM/yyyy", .month), ("MM-yyyy", .month), ("MM.yyyy", .month),
            ("yyyy年M月", .month),
            ("yyyy", .year)
        ]
        return result
    }
}

// MARK: - Amounts

/// Reads amounts the way spreadsheets show them: `$1,234.56`, `1.234,56 €`, `(500)`, `−500`, `1'234`.
struct BalanceAmountReader {
    /// Which of "." and "," is the decimal separator, decided on the whole file:
    /// one "1.234,56" settles what "1.234" means everywhere else.
    private let decimalSeparator: Character?

    /// - Parameter assumedDecimal: Used when the file doesn't settle it.
    init(texts: [String], assumedDecimal: Character? = nil) {
        var votes: [Character: Int] = [:]
        for text in texts {
            guard let number = Self.number(in: text) else { continue }
            let separators = number.digits.filter { $0 == "." || $0 == "," }
            guard let last = separators.last else { continue }
            let decimals = number.digits.distance(from: number.digits.lastIndex(of: last)!, to: number.digits.endIndex) - 1
            if Set(separators).count == 2 {
                votes[last, default: 0] += 1
            } else if separators.count > 1 {
                votes[last == "." ? "," : ".", default: 0] += 1
            } else if decimals != 3 || number.digits.hasPrefix("0") {
                votes[last, default: 0] += 1
            }
        }
        decimalSeparator = votes.max { $0.value < $1.value }?.key ?? assumedDecimal
    }

    static func isAmount(_ text: String) -> Bool { number(in: text) != nil }

    func amount(from text: String) -> Decimal? {
        guard let number = Self.number(in: text) else { return nil }
        // With no evidence in the file, a single separator before three digits groups thousands.
        var plain = ""
        for character in number.digits {
            if character == "." || character == "," {
                if character == decimalSeparator { plain.append(".") }
            } else {
                plain.append(character)
            }
        }
        guard let value = Decimal(string: plain, locale: Locale(identifier: "en_US_POSIX")) else { return nil }
        return number.isNegative ? -value : value
    }

    /// The digits and separators of a single amount, or nil for text, dates and percentages.
    private static func number(in text: String) -> (digits: String, isNegative: Bool)? {
        var text = text.asciiDigits
        guard !text.contains("%"), !text.contains("/"), !text.contains(":") else { return nil }

        var isNegative = false
        if text.hasPrefix("("), text.hasSuffix(")") {
            isNegative = true
            text = String(text.dropFirst().dropLast())
        }
        guard let start = text.firstIndex(where: \.isNumber), let end = text.lastIndex(where: \.isNumber) else { return nil }

        // Around the number: a sign and a currency (symbol or code), nothing longer.
        let around = text[..<start] + text[text.index(after: end)...]
        let signs = around.filter { "-−–".contains($0) }.count
        guard signs <= 1, around.filter(\.isLetter).count <= 3 else { return nil }
        if signs == 1 { isNegative.toggle() }

        var digits = ""
        var groups = 0
        for character in text[start...end] {
            if character.isWhitespace || character == "'" || character == "’" {
                // Spaces and apostrophes only group thousands.
                groups = 1
                digits.append("_")
            } else if character.isNumber || character == "." || character == "," {
                digits.append(character)
            } else {
                return nil
            }
        }
        if groups > 0 {
            let parts = digits.split(separator: "_", omittingEmptySubsequences: false)
            for part in parts.dropFirst() where part.prefix(while: \.isNumber).count != 3 { return nil }
            digits = parts.joined()
        }
        return (digits, isNegative)
    }
}

private extension String {
    /// Arabic digits and separators as ASCII, without direction marks.
    var asciiDigits: String {
        var result = ""
        for scalar in unicodeScalars {
            switch scalar.value {
            case 0x0660...0x0669: result.unicodeScalars.append(Unicode.Scalar(scalar.value - 0x0660 + 0x30)!)
            case 0x06F0...0x06F9: result.unicodeScalars.append(Unicode.Scalar(scalar.value - 0x06F0 + 0x30)!)
            case 0x066B: result.append(".")
            case 0x066C: result.append(",")
            case 0x200E, 0x200F, 0x061C: continue
            default: result.unicodeScalars.append(scalar)
            }
        }
        return result
    }
}

// MARK: - Import plan

/// How one series becomes an asset's history: a starting balance, then one value update per change.
struct BalanceImportPlan: Equatable {
    let initialBalance: Decimal
    let startDate: Date
    let updates: [BalanceTable.Point]

    /// - Parameters:
    ///   - tableStart: The table's first date. An account that appears later starts from zero, so it
    ///     doesn't raise net worth before it existed.
    ///   - existing: For an asset already in ByJo, when its data starts and its initial balance.
    ///     Only older balances are used, and today's balance never changes.
    /// - Returns: nil when there is nothing to add.
    init?(points: [BalanceTable.Point], tableStart: Date, existing: (start: Date, initialBalance: Decimal)? = nil) {
        var points = points
        let existingDay = existing.map { Calendar.current.startOfDay(for: $0.start) }
        if let existingDay { points.removeAll { $0.date >= existingDay } }
        guard let first = points.first else { return nil }

        let startsTable = first.date == tableStart
        var balance = startsTable ? first.value : 0
        initialBalance = balance
        startDate = first.date

        var updates: [BalanceTable.Point] = []
        for point in points where point.value != balance {
            updates.append(.init(date: point.date, value: point.value - balance))
            balance = point.value
        }
        // Joins the old balances to the value the asset already started from.
        if let existing, let existingDay, existing.initialBalance != balance {
            updates.append(.init(date: existingDay, value: existing.initialBalance - balance))
        }
        self.updates = updates
    }
}
