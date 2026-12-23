//
//  BalanceImportView.swift
//  ByJo
//

import SwiftData
import SwiftUI

struct BalanceImportState: Identifiable {
    let id = UUID()
    let filename: String
    let table: BalanceTable
}

/// Turns the columns of a net worth spreadsheet into assets with a history.
struct BalanceImportView: View {
    private struct Choice {
        var isIncluded: Bool
        /// Nil creates a new asset.
        var assetId: UUID?
        var type: AssetType
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @AppStorage("currencyCode") private var currencyCode: CurrencyCode = .usd

    @Query(sort: \Asset.name) private var assets: [Asset]

    let state: BalanceImportState

    @State private var choices: [Int: Choice] = [:]
    @State private var importedCount = 0
    @State private var showSuccess = false
    @State private var errorMessage: String?
    @State private var showError = false

    private var table: BalanceTable { state.table }

    var body: some View {
        let items = plannedItems
        NavigationStack {
            Form {
                fileSection
                ForEach(table.series) { series in
                    if choices[series.id] != nil {
                        seriesSection(series)
                    }
                }
            }
            .navigationTitle("Past Balances")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Import \(items.count)") { performImport(items) }
                        .disabled(items.isEmpty)
                        .fontWeight(.semibold)
                }
            }
            .alert("Import Complete", isPresented: $showSuccess) {
                Button("Done") { dismiss() }
            } message: {
                Text("Assets with imported history: \(importedCount)")
            }
            .alert("Import Failed", isPresented: $showError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
            .onAppear {
                if choices.isEmpty { choices = initialChoices() }
            }
        }
    }

    // MARK: - Sections

    private var fileSection: some View {
        Section {
            LabeledContent("File", value: state.filename)
            LabeledContent("First date", value: table.firstDate.formatted(date: .abbreviated, time: .omitted))
            LabeledContent("Last date", value: table.lastDate.formatted(date: .abbreviated, time: .omitted))
            LabeledContent("Latest total") {
                Text(latestTotal, format: .currency(code: currencyCode.rawValue))
            }
        } header: {
            Text("File Info")
        } footer: {
            VStack(alignment: .leading, spacing: 8) {
                Text("The latest total adds up the columns you include. It should match your spreadsheet.")
                if table.skippedFutureDates > 0 {
                    Text("Dates after today are left out.")
                }
            }
        }
    }

    private func seriesSection(_ series: BalanceTable.Series) -> some View {
        let choice = binding(for: series)
        return Section {
            Toggle(isOn: choice.isIncluded) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(series.name)
                        .font(.headline)
                    if let last = signedPoints(series).last {
                        Text(last.value, format: .currency(code: currencyCode.rawValue))
                            .font(.subheadline)
                            .foregroundStyle(last.value < 0 ? .red : .secondary)
                    }
                }
            }

            if choice.wrappedValue.isIncluded {
                Picker("Import into", selection: choice.assetId) {
                    Text("New asset").tag(UUID?.none)
                    ForEach(assets) { asset in
                        Text(asset.name).tag(UUID?.some(asset.id))
                    }
                }

                if choice.wrappedValue.assetId == nil {
                    Picker("Asset type", selection: choice.type) {
                        ForEach(AssetType.allCases, id: \.self) { type in
                            Text(type.displayName)
                        }
                    }
                }
            }
        } footer: {
            if choice.wrappedValue.isIncluded, let item = item(for: series) {
                if item.plan(tableStart: table.firstDate) == nil {
                    Text("ByJo already has data for this whole period, so nothing will be added.")
                } else if case .existing = item.destination {
                    Text("Only balances older than this asset's data are added. Its current balance doesn't change.")
                }
            } else if series.isTotal {
                Text("This looks like a total of other columns, so it's left out to avoid counting money twice.")
            }
        }
    }

    // MARK: - Choices

    private func binding(for series: BalanceTable.Series) -> Binding<Choice> {
        Binding(
            get: { choices[series.id] ?? Choice(isIncluded: false, assetId: nil, type: .bankAccount) },
            set: { choices[series.id] = $0 }
        )
    }

    /// Columns named like an asset go into it, and names like "Car Loan" suggest the type.
    private func initialChoices() -> [Int: Choice] {
        Dictionary(uniqueKeysWithValues: table.series.map { series in
            let match = assets.first { $0.name.localizedCaseInsensitiveCompare(series.name) == .orderedSame }
            return (series.id, Choice(isIncluded: !series.isTotal, assetId: match?.id, type: Self.suggestedType(for: series.name)))
        })
    }

    private static func suggestedType(for name: String) -> AssetType {
        func matches(_ typeName: String) -> Bool { name.localizedCaseInsensitiveContains(typeName) }
        let best = AssetType.allCases
            .filter { $0 != .other && (matches($0.displayName) || matches($0.rawValue)) }
            .max { $0.displayName.count < $1.displayName.count }
        if let best { return best }
        if matches("car loan") { return .autoLoan }
        if matches("loan") { return .personalLoan }
        return .bankAccount
    }

    private func signedPoints(_ series: BalanceTable.Series) -> [BalanceTable.Point] {
        guard let choice = choices[series.id] else { return series.points }
        let type = assets.first { $0.id == choice.assetId }?.type ?? choice.type
        return DataManager.BalanceImportItem.signed(series.points, for: type)
    }

    private func item(for series: BalanceTable.Series) -> DataManager.BalanceImportItem? {
        guard let choice = choices[series.id], choice.isIncluded else { return nil }
        let points = signedPoints(series)
        if let asset = assets.first(where: { $0.id == choice.assetId }) {
            return .init(destination: .existing(asset), points: points)
        }
        return .init(destination: .newAsset(name: series.name, type: choice.type), points: points)
    }

    private var plannedItems: [DataManager.BalanceImportItem] {
        table.series.compactMap(item).filter { $0.plan(tableStart: table.firstDate) != nil }
    }

    private var latestTotal: Decimal {
        table.series
            .filter { choices[$0.id]?.isIncluded == true }
            .reduce(0) { $0 + (signedPoints($1).last?.value ?? 0) }
    }

    // MARK: - Import

    private func performImport(_ items: [DataManager.BalanceImportItem]) {
        do {
            importedCount = try DataManager.importBalances(items, tableStart: table.firstDate, context: modelContext)
            showSuccess = true
        } catch {
            errorMessage = error.localizedDescription
            showError = true
        }
    }
}
