//
//  AssetFormFields.swift
//  ByJo
//

import SwiftUI

enum AssetFormField: Hashable {
    case name
    case balance
}

/// What an asset is, what it's worth and its name. Shared by onboarding and `EditAssetView`,
/// so adding an asset looks the same everywhere. Goes in a vertical `ScrollView`.
struct AssetFormFields: View {
    @Binding var type: AssetType
    @Binding var balanceString: String
    @Binding var name: String
    let isNegative: Bool
    let balanceTitle: LocalizedStringKey
    let currencyCode: CurrencyCode
    var focusedField: FocusState<AssetFormField?>.Binding
    /// Lets the currency be changed from the card. Only onboarding does: it's app-wide.
    var currencySelection: Binding<CurrencyCode>?
    /// Shows the plus/minus button, for an overdrawn account for example.
    var onToggleSign: (() -> Void)?

    private let commonTypes: [AssetType] = [
        .bankAccount, .savingsAccount, .cash, .stocks, .crypto, .primaryResidence, .vehicle, .mortgage, .creditCardDebt
    ]

    /// The common ones, plus the one picked under More.
    private var chips: [AssetType] {
        commonTypes.contains(type) ? commonTypes : [type] + commonTypes
    }

    private var parsedBalance: Decimal? {
        balanceString.isEmpty ? nil : Decimal(string: balanceString.normalizedAmountInput)
    }

    private var signedBalance: Decimal {
        let value = parsedBalance ?? 0
        return isNegative ? -abs(value) : value
    }

    var body: some View {
        VStack(spacing: 16) {
            typePicker

            balanceCard
                .padding(.horizontal, 24)

            nameField
                .padding(.horizontal, 24)
        }
    }

    // MARK: - Type

    private var typePicker: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(chips, id: \.self) { item in
                        chip(item)
                            .id(item)
                    }

                    Menu {
                        ForEach(AssetType.allCases.filter { !chips.contains($0) }, id: \.self) { item in
                            Button {
                                withMotionAnimation { type = item }
                            } label: {
                                Label(item.displayName, systemImage: item.icon)
                            }
                        }
                    } label: {
                        Label("More", systemImage: "ellipsis")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.primary)
                            .padding(.horizontal, 14)
                            .frame(minHeight: 44)
                            .background(Color(.secondarySystemBackground), in: Capsule())
                    }
                }
                .padding(.horizontal, 24)
            }
            // Keeps the selected type in view: one picked under More, or that of an asset
            // being edited, which the editor loads after this row has appeared.
            .onChange(of: type) { _, newType in
                withMotionAnimation { proxy.scrollTo(newType, anchor: .center) }
            }
        }
    }

    private func chip(_ item: AssetType) -> some View {
        let isSelected = item == type
        return Button {
            withMotionAnimation { type = item }
        } label: {
            Label(item.displayName, systemImage: isSelected ? "checkmark" : item.icon)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(isSelected ? Color.white : Color.primary)
                .padding(.horizontal, 14)
                .frame(minHeight: 44)
                .background(isSelected ? Color.accentColor : Color(.secondarySystemBackground), in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    // MARK: - Balance

    private var balanceCard: some View {
        VStack(spacing: 4) {
            HStack(spacing: 12) {
                Text(balanceTitle)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)

                Spacer(minLength: 8)

                if let onToggleSign {
                    Button(action: onToggleSign) {
                        Image(systemName: isNegative ? "minus.circle.fill" : "plus.forwardslash.minus")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(isNegative ? Color.red : Color.accentColor)
                            .frame(minWidth: 44, minHeight: 44, alignment: .trailing)
                            .padding(.vertical, -10)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("Negative"))
                    .accessibilityAddTraits(isNegative ? .isSelected : [])
                }

                if let currencySelection {
                    Menu {
                        Picker("Currency", selection: currencySelection) {
                            ForEach(CurrencyCode.allCases, id: \.self) { code in
                                Text(verbatim: "\(code.localizedName) (\(code.rawValue))").tag(code)
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Text(verbatim: currencyCode.rawValue)
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.caption2)
                        }
                        .font(.subheadline.weight(.semibold))
                    }
                    .accessibilityLabel(Text("Currency"))
                    .accessibilityValue(Text(verbatim: currencyCode.localizedName))
                }
            }

            TextField("0", text: $balanceString)
                .scaledFont(size: 52, weight: .bold, design: .rounded, maxSize: 88)
                .minimumScaleFactor(0.5)
                .foregroundStyle(isNegative ? Color.red : Color.primary)
                .accessibilityLabel(Text(balanceTitle))
                .multilineTextAlignment(.center)
                .keyboardType(.decimalPad)
                .focused(focusedField, equals: .balance)

            // Keeps its line while empty, so the card doesn't jump on the first digit.
            Text(signedBalance.formatted(.currency(code: currencyCode.rawValue)))
                .font(.callout)
                .foregroundStyle(.secondary)
                .opacity(parsedBalance == nil ? 0 : 1)
                .accessibilityHidden(parsedBalance == nil)
        }
        .padding(16)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 20))
        .contentShape(Rectangle())
        .onTapGesture { focusedField.wrappedValue = .balance }
    }

    // MARK: - Name

    /// Optional: an empty name becomes the type's name, e.g. "Bank Account".
    private var nameField: some View {
        HStack(spacing: 12) {
            Image(systemName: "pencil")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            TextField("Name (optional)", text: $name)
                .accessibilityLabel(Text("Name"))
                .focused(focusedField, equals: .name)
                .autocorrectionDisabled()
                .submitLabel(.done)
        }
        .padding(16)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
        // The whole box starts typing, not just the line of text in it.
        .contentShape(Rectangle())
        .onTapGesture { focusedField.wrappedValue = .name }
    }
}
