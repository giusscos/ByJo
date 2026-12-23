//
//  RecurringOperationListView.swift
//  ByJo
//
//  Created by Giuseppe Cosenza on 08/08/25.
//

import SwiftData
import SwiftUI

struct RecurringOperationListView: View {
    @Environment(\.modelContext) var modelContext
    
    @Query var operations: [AssetOperation]
    
    var filteredOperations: [OperationByDate] {
        let filteredOperations = operations.filter({ operation in operation.frequency != .single })
        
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
    
    var body: some View {
        List {
            ForEach(filteredOperations) { item in
                Section {
                    ForEach(item.operations) { operation in
                        NavigationLink {
                            OperationDetailView(operation: operation)
                        } label: {
                            OperationRow(operation: operation)
                        }
                        .tag(operation)
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) {
                                deleteOperation(operation: operation)
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                    }
                } header: {
                    Text(item.date.formatted(.dateTime.day().month().year()))
                        .headerProminence(.increased)
                }
            }
        }
        .overlay {
            if filteredOperations.isEmpty {
                ContentUnavailableView("No recurring operations yet", systemImage: "repeat", description: Text("Schedule bills and income, with a reminder when each one is due."))
            }
        }
        .readableContentWidth()
        .navigationTitle("Recurring Operations")
    }
    
    private func deleteOperation(operation: AssetOperation) {
        if let seriesId = operation.seriesId {
            cancelRecurringNotifications(seriesId: seriesId)
        }
        modelContext.delete(operation)
    }
}

#Preview {
    RecurringOperationListView()
}
