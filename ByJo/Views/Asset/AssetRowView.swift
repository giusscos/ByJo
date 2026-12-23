//
//  AssetRowView.swift
//  ByJo
//
//  Created by Giuseppe Cosenza on 31/07/25.
//

import SwiftUI

struct AssetRowView: View {
    @AppStorage("currencyCode") var currency: CurrencyCode = .usd
    @AppStorage("compactNumber") var compactNumber: Bool = true
    
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var asset: Asset
    
    var body: some View {
        AdaptiveStack(spacing: 12) {
            // At accessibility sizes the icon would only push the name down.
            if !dynamicTypeSize.isAccessibilitySize {
                AssetTypeIcon(type: asset.type)
            }

            VStack (alignment: .leading, spacing: 2) {
                Text(asset.name)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? 3 : 1)
                    .font(.headline)

                Text(asset.type.displayName)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            
            Spacer(minLength: 0)
            
            Text(asset.calculateCurrentBalance(), format: compactNumber ? .currency(code: currency.rawValue).notation(.compactName) : .currency(code: currency.rawValue))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .font(.title3)
                .fontWeight(.semibold)
                .foregroundStyle(asset.type.isDebt ? Color.red : Color.primary)
                .contentTransition(.numericText(value: compactNumber ? 0 : 1))
        }
    }
}

#Preview {
    AssetRowView(asset: Asset(name: "Bank", initialBalance: 100.0))
}
