//
//  AssetDetailView.swift
//  ByJo
//
//  Created by Giuseppe Cosenza on 04/11/24.
//

import Charts
import SwiftData
import SwiftUI

struct AssetDetailView: View {
    enum ActiveSheet: Identifiable {
        case editAsset
        case updateValue
        case createOperation
        case editOperation(AssetOperation)
        case createGoal
        case editGoal(Goal)
        case viewCategories
        case swapAssetOperation
        
        var id: String {
            switch self {
                case .editAsset:
                    return "editAsset"
                case .updateValue:
                    return "updateValue"
                case .createOperation:
                    return "createOperation"
                case .editOperation(let operation):
                    return "editOperation-\(operation.id)"
                case .createGoal:
                    return "creteGoal"
                case .editGoal(let goal):
                    return "editGoal-\(goal.id)"
                case .viewCategories:
                    return "viewCategories"
                case .swapAssetOperation:
                    return "swapAssetOperation"
            }
        }
    }
    
    @Environment(\.modelContext) var modelContext
    @Environment(\.dismiss) private var dismiss

    @AppStorage("currencyCode") private var currencyCode: CurrencyCode = .usd
    @AppStorage("showAssetBalanceChart") private var showAssetBalanceChart: Bool = true
    
    var asset: Asset

    @Query var categories: [CategoryOperation]
    @Query var assets: [Asset]
    @Query var allOperations: [AssetOperation]
    
    @State private var activeSheet: ActiveSheet?
    @State private var filterCategory: CategoryOperation?
    @State private var isEditMode: EditMode = .inactive
    @State private var selectedOperations = Set<AssetOperation>()
    @State private var showingBulkDeleteAlert = false
    @State private var showingBulkCategorySheet = false
    @State private var showingBulkAssetSheet = false

    
    var filteredAndSortedOperations: [OperationByDate] {
        var filteredOperations = asset.operations ?? []
        
        if let category = filterCategory {
            filteredOperations = filteredOperations.filter { $0.category == category }
        }
        
        return groupOperationsByDate(filteredOperations)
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
        }.sorted { $0.date > $1.date }
    }
    
    private var categoriesInUse: [CategoryOperation] {
        let used = Set((asset.operations ?? []).compactMap(\.category))
        return categories.filter(used.contains)
    }

    private func linkedOperation(for operation: AssetOperation) -> AssetOperation? {
        guard let swapId = operation.swapId else { return nil }
        return allOperations.first(where: { $0.id != operation.id && $0.swapId == swapId })
    }

    /// Operations need a category, so without one that comes first.
    private func addOperation() {
        activeSheet = categories.isEmpty ? .viewCategories : .createOperation
    }

    private var balanceHeader: some View {
        VStack(spacing: 20) {
            VStack(spacing: 4) {
                HStack(spacing: 6) {
                    Image(systemName: asset.type.icon)
                    Text(asset.type.displayName)
                }
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)

                // To the cent, whatever the amount setting: this is the place to check it.
                Text(asset.calculateCurrentBalance(), format: .currency(code: currencyCode.rawValue))
                    .scaledFont(size: 40, weight: .bold, design: .rounded, maxSize: 72)
                    .foregroundStyle(asset.type.isDebt ? Color.red : Color.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .contentTransition(.numericText())
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(asset.type.displayName))
            .accessibilityValue(Text(asset.calculateCurrentBalance().accessibilityCurrency(currencyCode)))

            QuickActionsRow(actions: [
                QuickAction(id: "operation", title: "Operation", accessibilityTitle: "Add operation", icon: "plus", isProminent: true, action: addOperation),
                QuickAction(id: "value", title: "Update value", accessibilityTitle: "Update value", icon: "arrow.triangle.2.circlepath") { activeSheet = .updateValue },
                QuickAction(id: "swap", title: "Move money", accessibilityTitle: "Transfer Between Assets", icon: "arrow.left.arrow.right", isEnabled: assets.count > 1) { activeSheet = .swapAssetOperation },
                QuickAction(id: "goal", title: "Goal", accessibilityTitle: "Add goal", icon: "target") { activeSheet = .createGoal }
            ])
        }
        .frame(maxWidth: .infinity)
    }

    var body: some View {
        List(selection: $selectedOperations) {
            Section {
                balanceHeader
                    .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
            }

            if showAssetBalanceChart {
                AssetBalanceHistorySection(asset: asset)
            }

            if !(asset.goals ?? []).isEmpty {
                Section("Goals") {
                    ForEach(asset.goals ?? []) { goal in
                        NavigationLink {
                            GoalDetailView(goal: goal, asset: asset)
                        } label: {
                            GoalRowView(goal: goal, asset: asset)
                        }
                    }
                }
            }

            if let filterCategory {
                ActiveFiltersRow(names: [filterCategory.name]) { self.filterCategory = nil }
            }

            if !filteredAndSortedOperations.isEmpty {
                ForEach(filteredAndSortedOperations) { item in
                    Section {
                        ForEach(item.operations) { operation in
                            NavigationLink {
                                OperationDetailView(operation: operation, linkedOperation: linkedOperation(for: operation))
                            } label: {
                                OperationRow(operation: operation, showsAsset: false)
                            }
                            .tag(operation)
                            .swipeActions (edge: .trailing) {
                                Button (role: .destructive) {
                                    deleteOperation(operation)
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                                
                                Button {
                                    activeSheet = .editOperation(operation)
                                } label: {
                                    Label("Edit", systemImage: "pencil")
                                }
                                .tint(.blue)
                            }
                        }
                    } header: {
                        Text(item.date.formatted(.dateTime.day().month().year()))
                            .headerProminence(.increased)
                    }
                }
            } else {
                EmptyStateView(
                    icon: "arrow.up.arrow.down",
                    title: "No operations yet",
                    actionTitle: "Add operation",
                    action: addOperation
                )
            }
        }
        .navigationTitle(asset.name)
        .navigationBarTitleDisplayMode(.inline)
        // Deleted from its editor: nothing left to show.
        .onChange(of: assets) { _, new in
            if !new.contains(asset) { dismiss() }
        }
        .toolbar {
            if isEditMode == .active {
                ToolbarItem(placement: .confirmationAction) {
                    EditButton()
                }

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
                        .disabled(assets.count < 2)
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
                // Stays in reach once the row under the balance has scrolled away.
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: addOperation) {
                        VersionedLabel(title: "Add operation", newSystemImage: "plus", oldSystemImage: "plus.circle.fill")
                    }
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button {
                            activeSheet = .editAsset
                        } label: {
                            Label("Edit asset", systemImage: "pencil")
                        }

                        Button {
                            withAnimation { showAssetBalanceChart.toggle() }
                        } label: {
                            Label(
                                showAssetBalanceChart ? "Hide chart" : "Show chart",
                                systemImage: showAssetBalanceChart ? "eye.slash" : "chart.line.uptrend.xyaxis"
                            )
                        }

                        if !(asset.operations ?? []).isEmpty {
                            Section("Operations") {
                                Button {
                                    withAnimation { isEditMode = .active }
                                } label: {
                                    Label("Select Operations", systemImage: "checkmark.circle")
                                }

                                Picker("By Category", selection: $filterCategory.animation()) {
                                    Text("All").tag(CategoryOperation?.none)
                                    ForEach(categoriesInUse) { category in
                                        Text(category.name).tag(CategoryOperation?.some(category))
                                    }
                                }
                                .pickerStyle(.menu)
                            }
                        }
                    } label: {
                        VersionedLabel(title: "Menu", newSystemImage: "ellipsis", oldSystemImage: "ellipsis.circle")
                    }
                }
            }
        }
        // After .toolbar, so the toolbar's EditButton reads and toggles this binding.
        .environment(\.editMode, $isEditMode)
        .sheet(item: $activeSheet) { sheet in
            switch sheet {
                case .editAsset:
                    EditAssetView(asset: asset)
                case .updateValue:
                    UpdateAssetValueView(asset: asset)
                case .createGoal:
                    EditGoalView(asset: asset)
                case .editGoal(let goal):
                    EditGoalView(goal: goal, asset: asset)
                case .createOperation:
                    if let category = categories.first {
                        EditAssetOperationView(asset: asset, category: category)
                    }
                case .editOperation(let operation):
                    if let category = categories.first {
                        EditAssetOperationView(operation: operation, asset: asset, category: category)
                    }
                case .viewCategories:
                    CategoryOperationView()
                case .swapAssetOperation:
                    if assets.count > 1, let assetTo = assets.filter({ asset in
                        asset != self.asset
                    }).first {
                        AssetAmountSwapView(assetFrom: asset, assetTo: assetTo)
                    }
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
                List(assets.filter { $0 != asset }) { target in
                    Button {
                        reassignAsset(target)
                    } label: {
                        Label(target.name, systemImage: "building.columns")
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
    }
    
    private func deleteOperation(_ operation: AssetOperation) {
        if let swapId = operation.swapId,
           let linked = allOperations.first(where: { $0.id != operation.id && $0.swapId == swapId }) {
            modelContext.delete(linked)
        }
        modelContext.delete(operation)
    }

    private func reassignCategory(_ category: CategoryOperation) {
        for operation in selectedOperations {
            operation.category = category
        }
        selectedOperations.removeAll()
        isEditMode = .inactive
        showingBulkCategorySheet = false
    }

    private func reassignAsset(_ target: Asset) {
        for operation in selectedOperations {
            operation.asset = target
        }
        selectedOperations.removeAll()
        isEditMode = .inactive
        showingBulkAssetSheet = false
    }

    private func deleteSelectedOperations() {
        for operation in selectedOperations {
            withAnimation {
                deleteOperation(operation)
            }
        }
        selectedOperations.removeAll()
        isEditMode = .inactive
    }
}

#Preview {
    AssetDetailView(asset: Asset(name: "Cash", initialBalance: 0))
}
