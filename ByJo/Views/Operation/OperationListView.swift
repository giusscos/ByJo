//
//  OperationView.swift
//  ByJo
//
//  Created by Giuseppe Cosenza on 04/11/24.
//

import SwiftUI
import SwiftData

enum OperationListViewSheet: Identifiable {
    case create
    case edit(AssetOperation)
    case createAsset
    case viewCategories
    
    var id: String {
        switch self {
            case .create:
                return "create"
            case .edit(let operation):
                return "edit-\(operation.id)"
            case .createAsset:
                return "createAsset"
            case .viewCategories:
                return "viewCategories"
        }
    }
}

struct OperationListView: View {
    
    enum OperationSortOrder: String, CaseIterable, Codable {
        case date
        case name
        case amount
    
        var displayName: String {
            switch self {
                case .date: return NSLocalizedString("Date", comment: "")
                case .name: return NSLocalizedString("Name", comment: "")
                case .amount: return NSLocalizedString("Amount", comment: "")
            }
        }
    }
    
    @Environment(\.modelContext) var modelContext
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @Query(sort: \AssetOperation.date, order: .reverse) var operations: [AssetOperation]
    
    @Query var assets: [Asset]
    
    @Query var categories: [CategoryOperation]
    
    @State private var activeSheet: OperationListViewSheet?
    @State private var operationToDelete: AssetOperation?
    @State private var showingBulkDeleteAlert = false
    @State private var showingBulkCategorySheet = false
    @State private var showingBulkAssetSheet = false

    @State private var selectedAsset: Asset?
    @State private var isEditMode: EditMode = .inactive
    @State private var filterCategory: CategoryOperation?
    @State private var filterMerchant: String?
    @State private var selectedOperations = Set<AssetOperation>()

    @State private var sortOrder: OperationSortOrder = .date
    @State private var isAscending: Bool = false
    @State private var showRecurringOnly: Bool = false

    var uniqueMerchants: [String] {
        Array(Set(operations.map { $0.name }.filter { !$0.isEmpty })).sorted()
    }

    private var filterNames: [String] {
        var names = [selectedAsset?.name, filterCategory?.name, filterMerchant].compactMap(\.self)
        if showRecurringOnly { names.append(NSLocalizedString("Recurring only", comment: "")) }
        return names
    }

    private func clearFilters() {
        selectedAsset = nil
        filterCategory = nil
        filterMerchant = nil
        showRecurringOnly = false
    }

    private var sortedOperations: [AssetOperation] {
        var filteredOperations = operations

        if let asset = selectedAsset {
            filteredOperations = filteredOperations.filter { $0.asset == asset }
        }

        if let category = filterCategory {
            filteredOperations = filteredOperations.filter { $0.category == category }
        }

        if let merchant = filterMerchant {
            filteredOperations = filteredOperations.filter { $0.name == merchant }
        }

        if showRecurringOnly {
            filteredOperations = filteredOperations.filter { $0.frequency != .single }
        }
        
        switch sortOrder {
        case .date:
            filteredOperations = filteredOperations.sorted { isAscending ? $0.date < $1.date : $0.date > $1.date }
        case .name:
            filteredOperations = filteredOperations.sorted {
                isAscending ? $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending : $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedDescending
            }
        case .amount:
            filteredOperations = filteredOperations.sorted { isAscending ? $0.amount < $1.amount : $0.amount > $1.amount }
        }
        
        return filteredOperations
    }

    var filteredAndSortedOperations: [OperationByDate] {
        groupOperationsByDate(sortedOperations)
    }
    
    func groupOperationsByDate(_ operations: [AssetOperation]) -> [OperationByDate] {
        let calendar = Calendar.current
        let normalizedOperations = operations.map { operation -> (Date, AssetOperation) in
            let components = calendar.dateComponents([.year, .month, .day], from: operation.date)
            let normalizedDate = calendar.date(from: components)!
            return (normalizedDate, operation)
        }
        
        let groupedDict = Dictionary(grouping: normalizedOperations) { $0.0 }
        
        return groupedDict.map { (date, operationPairs) in
            OperationByDate(date: date, operations: operationPairs.map { $0.1 })
        }.sorted { sortOrder == .date && isAscending ? $0.date < $1.date : $0.date > $1.date }
    }
    
    /// Single operation shown in the detail column on regular width.
    private var detailOperation: AssetOperation? {
        guard isEditMode == .inactive, selectedOperations.count == 1 else { return nil }
        return selectedOperations.first
    }

    var body: some View {
        // Regular width (iPhone Duo inner display, iPad) shows list + detail side by side,
        // driven by list selection; compact width keeps push navigation.
        if horizontalSizeClass == .regular {
            NavigationSplitView {
                operationList
                    .navigationSplitViewColumnWidth(min: 320, ideal: 380, max: 440)
            } detail: {
                if let operation = detailOperation {
                    NavigationStack {
                        OperationDetailView(operation: operation, linkedOperation: linkedOperation(for: operation))
                    }
                    .id(operation.id)
                } else {
                    ContentUnavailableView("Select an operation", systemImage: "book.pages", description: Text("Pick an operation to see its details."))
                }
            }
            // Open with the most recent operation shown, so the detail column is never an empty half-screen.
            .onAppear(perform: selectFirstOperationIfNeeded)
            .onChange(of: operations) { _, _ in selectFirstOperationIfNeeded() }
        } else {
            NavigationStack {
                operationList
            }
        }
    }

    private func selectFirstOperationIfNeeded() {
        guard horizontalSizeClass == .regular, isEditMode == .inactive, selectedOperations.isEmpty,
              let first = filteredAndSortedOperations.first?.operations.first else { return }
        selectedOperations = [first]
    }

    private func linkedOperation(for operation: AssetOperation) -> AssetOperation? {
        guard let swapId = operation.swapId else { return nil }
        return operations.first(where: { $0.id != operation.id && $0.swapId == swapId })
    }

    private var operationList: some View {
        List(selection: $selectedOperations) {
            if !filterNames.isEmpty {
                ActiveFiltersRow(names: filterNames, onClear: clearFilters)
            }

            if assets.isEmpty {
                EmptyStateView(
                    icon: "building.columns.fill",
                    title: "Add your first asset",
                    message: "Add your assets, then log income and expenses to see your net worth and monthly progress.",
                    actionTitle: "Add asset"
                ) {
                    activeSheet = .createAsset
                }
            } else if operations.isEmpty {
                EmptyStateView(
                    icon: "arrow.up.arrow.down",
                    title: "Log your first transaction",
                    message: "Tap + to record inflows or outflows and keep your balances up to date.",
                    actionTitle: "Add operation",
                    action: addOperation
                )
            } else if sortedOperations.isEmpty {
                Text("No operations found 😕")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
            } else {
                OperationByDateSectionView(
                    filteredAndSortedOperations: sortOrder == .date ? filteredAndSortedOperations : [],
                    activeSheet: $activeSheet,
                    linksToDetail: horizontalSizeClass != .regular,
                    flatOperations: sortOrder == .date ? nil : sortedOperations
                )
            }
        }
        .navigationTitle("Operations")
        .toolbar {
            if !operations.isEmpty {
                ToolbarItem(placement: .topBarLeading) {
                    EditButton()
                }
            }
            
            if isEditMode == .active {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button {
                            showingBulkCategorySheet = true
                        } label: {
                            Label("Change Category", systemImage: "tag")
                        }
                        .disabled(categories.isEmpty)

                        Button {
                            showingBulkAssetSheet = true
                        } label: {
                            Label("Change Asset", systemImage: "building.columns")
                        }
                        .disabled(assets.isEmpty)
                    } label: {
                        Label("Reassign", systemImage: "arrow.left.arrow.right")
                    }
                    .disabled(selectedOperations.isEmpty)
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .destructive) {
                        showingBulkDeleteAlert = true
                    } label: {
                        Label("Delete", systemImage: "trash")
                    }
                    .tint(.red)
                    .disabled(selectedOperations.isEmpty)
                }
            } else {
                if !assets.isEmpty {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button(action: addOperation) {
                            VersionedLabel(title: "Add operation", newSystemImage: "plus", oldSystemImage: "plus.circle.fill")
                        }
                    }
                }

                if !operations.isEmpty {
                    ToolbarItem(placement: .topBarTrailing) {
                        filterMenu
                    }
                }
            }
        }
        .environment(\.editMode, $isEditMode)
        .sheet(item: $activeSheet) { sheet in
            switch sheet {
                case .create:
                    // Starts from the account and category used last.
                    if let asset = operations.first(where: \.isCashFlow)?.asset ?? assets.first,
                       let category = operations.first(where: \.isCashFlow)?.category ?? categories.first {
                        EditAssetOperationView(asset: asset, category: category)
                    }
                case .edit(let operation):
                    if let category = operation.category ?? categories.first {
                        EditAssetOperationView(operation: operation, asset: operation.asset, category: category)
                    }
                case .createAsset:
                    EditAssetView()
                case .viewCategories:
                    CategoryOperationView()
            }
        }
        .sheet(isPresented: $showingBulkCategorySheet) {
            NavigationStack {
                List(categories) { category in
                    Button {
                        reassignCategory(category)
                    } label: {
                        Label(category.name, systemImage: "tag")
                            .foregroundStyle(.primary)
                    }
                }
                .navigationTitle("Change Category")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { showingBulkCategorySheet = false }
                    }
                }
            }
            .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showingBulkAssetSheet) {
            NavigationStack {
                List(assets) { asset in
                    Button {
                        reassignAsset(asset)
                    } label: {
                        Label(asset.name, systemImage: "building.columns")
                            .foregroundStyle(.primary)
                    }
                }
                .navigationTitle("Change Asset")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { showingBulkAssetSheet = false }
                    }
                }
            }
            .presentationDetents([.medium, .large])
        }
        .confirmationDialog("Delete Operations", isPresented: $showingBulkDeleteAlert) {
            Button("Cancel", role: .cancel) { }
            Button("Delete", role: .destructive) {
                deleteSelectedOperations()
            }
        }
        // Drop deleted operations so the detail column never shows a removed record.
        .onChange(of: operations) { _, new in
            selectedOperations.formIntersection(new)
        }
    }

    /// Operations need a category, so without one that comes first.
    private func addOperation() {
        activeSheet = categories.isEmpty ? .viewCategories : .create
    }

    private var filterMenu: some View {
        Menu {
            // Choosing the same order again turns it around.
            Section("Sort By") {
                ForEach(OperationSortOrder.allCases, id: \.self) { sort in
                    Button {
                        withAnimation {
                            if sortOrder == sort {
                                isAscending.toggle()
                            } else {
                                sortOrder = sort
                                isAscending = sort == .name
                            }
                        }
                    } label: {
                        if sortOrder == sort {
                            Label(sort.displayName, systemImage: isAscending ? "arrow.up" : "arrow.down")
                        } else {
                            Text(sort.displayName)
                        }
                    }
                    .accessibilityValue(Text(sortOrder == sort ? (isAscending ? "Ascending" : "Descending") : ""))
                }
            }

            Section("Filters") {
                Picker("By Asset", selection: $selectedAsset.animation()) {
                    Text("All").tag(Asset?.none)
                    ForEach(assets) { asset in
                        Text(asset.name).tag(Asset?.some(asset))
                    }
                }
                .pickerStyle(.menu)

                Picker("By Category", selection: $filterCategory.animation()) {
                    Text("All").tag(CategoryOperation?.none)
                    ForEach(categories) { category in
                        Text(category.name).tag(CategoryOperation?.some(category))
                    }
                }
                .pickerStyle(.menu)

                Picker("By Merchant", selection: $filterMerchant.animation()) {
                    Text("All").tag(String?.none)
                    ForEach(uniqueMerchants, id: \.self) { merchant in
                        Text(merchant).tag(String?.some(merchant))
                    }
                }
                .pickerStyle(.menu)

                Toggle(isOn: $showRecurringOnly.animation()) {
                    Label("Recurring only", systemImage: "repeat")
                }
            }
        } label: {
            FilterMenuLabel(isActive: !filterNames.isEmpty)
        }
    }

    private func reassignCategory(_ category: CategoryOperation) {
        for operation in selectedOperations {
            operation.category = category
        }
        selectedOperations.removeAll()
        isEditMode = .inactive
        showingBulkCategorySheet = false
    }

    private func reassignAsset(_ asset: Asset) {
        for operation in selectedOperations {
            operation.asset = asset
        }
        selectedOperations.removeAll()
        isEditMode = .inactive
        showingBulkAssetSheet = false
    }

    private func deleteSelectedOperations() {
        for operation in selectedOperations {
            withAnimation {
                modelContext.delete(operation)
            }
        }
        
        selectedOperations.removeAll()
        
        isEditMode = .inactive
    }
}

#Preview {
    OperationListView()
}
