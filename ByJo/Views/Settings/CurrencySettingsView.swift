//
//  CurrencySettingsView.swift
//  ByJo
//

import SwiftUI

/// The currency amounts are shown in, by name and searchable.
struct CurrencySettingsView: View {
    @AppStorage("currencyCode") private var currencyCode: CurrencyCode = .usd
    @Environment(\.dismiss) private var dismiss
    @State private var searchText = ""

    private var currencies: [CurrencyCode] {
        guard !searchText.isEmpty else { return CurrencyCode.allCases }
        return CurrencyCode.allCases.filter {
            $0.rawValue.localizedCaseInsensitiveContains(searchText)
                || $0.localizedName.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        List(currencies, id: \.self) { currency in
            let isSelected = currency == currencyCode
            Button {
                currencyCode = currency
                dismiss()
            } label: {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: currency.localizedName)
                            .foregroundStyle(Color.primary)
                        Text(verbatim: currency.rawValue)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                    if isSelected {
                        Image(systemName: "checkmark")
                            .fontWeight(.semibold)
                            .foregroundStyle(.tint)
                            .accessibilityHidden(true)
                    }
                }
                .contentShape(Rectangle())
            }
            .accessibilityAddTraits(isSelected ? .isSelected : [])
        }
        .searchable(text: $searchText)
        .overlay {
            if currencies.isEmpty { ContentUnavailableView.search(text: searchText) }
        }
        .navigationTitle("Currency")
        .navigationBarTitleDisplayMode(.inline)
    }
}

extension CurrencyCode {
    /// "Euro", "US Dollar", in the app's language.
    var localizedName: String {
        Locale.current.localizedString(forCurrencyCode: rawValue)?.localizedCapitalized ?? rawValue
    }
}
