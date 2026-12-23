//
//  OperationRow.swift
//  ByJo
//
//  Created by Giuseppe Cosenza on 05/11/24.
//

import SwiftUI

struct OperationRow: View {
    @AppStorage("currencyCode") var currency: CurrencyCode = .usd
    @AppStorage("compactNumber") var compactNumber: Bool = true
    
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var operation: AssetOperation
    /// Off on the asset's own screen, where every row would repeat its name.
    var showsAsset = true
    /// On when the list isn't grouped by day.
    var showsDate = false

    private var icon: (name: String, color: Color) {
        if operation.swapId != nil { return ("arrow.left.arrow.right", .blue) }
        return operation.amount > 0 ? ("arrow.up", .rise) : ("arrow.down", .fall)
    }

    private var details: String {
        var parts = [showsDate
            ? operation.date.formatted(.dateTime.day().month().year())
            : operation.date.formatted(.dateTime.hour().minute())]
        if showsAsset, let asset = operation.asset { parts.append(asset.name) }
        if let category = operation.category, category.name != operation.name { parts.append(category.name) }
        return parts.joined(separator: " · ")
    }

    var body: some View {
        AdaptiveStack(spacing: 12) {
            if !dynamicTypeSize.isAccessibilitySize {
                Image(systemName: icon.name)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(icon.color)
                    .frame(width: 36, height: 36)
                    .background(icon.color.opacity(0.14), in: Circle())
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(operation.name)
                    .font(.headline)

                Text(verbatim: details)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .lineLimit(dynamicTypeSize.isAccessibilitySize ? 3 : 1)
            
            Spacer(minLength: 0)

            // Signed, so the direction doesn't depend on the arrow or its color.
            Text(operation.amount, format: compactNumber
                 ? .currency(code: currency.rawValue).notation(.compactName).sign(strategy: .always(showZero: false))
                 : .currency(code: currency.rawValue).sign(strategy: .always(showZero: false)))
                .font(.title3)
                .fontWeight(.semibold)
                .contentTransition(.numericText(value: compactNumber ? 0 : 1))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(operation.name))
        .accessibilityValue(Text(verbatim: accessibilityValue))
    }

    /// "Outflow, $12.50, 9:41 AM, BuddyBank": the direction the arrow shows, then the details.
    private var accessibilityValue: String {
        let kind = NSLocalizedString(operation.swapId != nil ? "Swap" : (operation.amount > 0 ? "Inflow" : "Outflow"), comment: "")
        var parts = [kind, abs(operation.amount).accessibilityCurrency(currency), showsDate ? operation.date.formatted(date: .long, time: .omitted) : operation.date.formatted(.dateTime.hour().minute())]
        if showsAsset, let asset = operation.asset { parts.append(asset.name) }
        if let category = operation.category, category.name != operation.name { parts.append(category.name) }
        return parts.joined(separator: ", ")
    }
}

#Preview {
    OperationRow(operation:
        AssetOperation(
            name: "🚗 Transport",
            date: .now,
            amount: 1000.0,
            asset: Asset(name: "BuddyBank", initialBalance: 10000.0),
            category: CategoryOperation(name: "Bank Accouunt")
        ),
    )
}
