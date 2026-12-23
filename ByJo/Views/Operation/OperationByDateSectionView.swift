//
//  OperationByDateSectionView.swift
//  ByJo
//
//  Created by Giuseppe Cosenza on 25/08/25.
//

import SwiftData
import SwiftUI

struct OperationByDateSectionView: View {
    @Environment(\.modelContext) var modelContext
    
    var filteredAndSortedOperations: [OperationByDate]
    
    @Binding var activeSheet: OperationListViewSheet?

    /// False when a split view shows the selected row's detail instead of pushing it.
    var linksToDetail: Bool = true

    /// Sorted by name or amount: one list, with the date on each row.
    var flatOperations: [AssetOperation]?

    @Query var allOperations: [AssetOperation]
    
    func linkedOperation(for operation: AssetOperation) -> AssetOperation? {
        guard let swapId = operation.swapId else { return nil }
        return allOperations.first(where: { $0.id != operation.id && $0.swapId == swapId })
    }
    
    var body: some View {
        if let flatOperations {
            Section { rows(flatOperations) }
        } else {
            ForEach(filteredAndSortedOperations) { item in
                Section {
                    rows(item.operations)
                } header: {
                    Text(item.date.formatted(.dateTime.day().month().year()))
                        .headerProminence(.increased)
                }
            }
        }
    }

    private func rows(_ operations: [AssetOperation]) -> some View {
        ForEach(operations) { operation in
            let linked = linkedOperation(for: operation)
            Group {
                if linksToDetail {
                    NavigationLink {
                        OperationDetailView(operation: operation, linkedOperation: linked)
                    } label: {
                        OperationRow(operation: operation, showsDate: flatOperations != nil)
                    }
                } else {
                    OperationRow(operation: operation, showsDate: flatOperations != nil)
                }
            }
            .tag(operation)
            .swipeActions(edge: .trailing) {
                Button(role: .destructive) {
                    deleteOperation(operation: operation, linkedOperation: linked)
                } label: {
                    Label("Delete", systemImage: "trash")
                }

                Button {
                    activeSheet = .edit(operation)
                } label: {
                    Label("Edit", systemImage: "pencil")
                }
                .tint(.blue)
            }
        }
    }
    
    private func deleteOperation(operation: AssetOperation, linkedOperation: AssetOperation?) {
        if let seriesId = operation.seriesId {
            cancelRecurringNotifications(seriesId: seriesId)
        }
        
        withAnimation {
            if let linkedOperation = linkedOperation {
                modelContext.delete(linkedOperation)
            }
            modelContext.delete(operation)
        }
    }
}

#Preview {
    OperationByDateSectionView(filteredAndSortedOperations: [], activeSheet: .constant(nil))
}
