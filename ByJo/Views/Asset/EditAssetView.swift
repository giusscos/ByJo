//
//  EditAssetView.swift
//  ByJo
//
//  Created by Giuseppe Cosenza on 04/11/24.
//

import SwiftData
import SwiftUI

struct EditAssetView: View {
    @FocusState private var focusedField: AssetFormField?

    @Environment(\.modelContext) var modelContext
    @Environment(\.dismiss) var dismiss

    @AppStorage("currencyCode") var currencyCode: CurrencyCode = .usd
    @Environment(Store.self) private var store
    @Query private var allAssets: [Asset]

    var asset: Asset?

    /// Whether the free plan's asset cap applied when the sheet opened. Frozen on appear
    /// so saving the 3rd asset doesn't flip the closing sheet to the paywall.
    @State private var wasAtFreeLimit: Bool?

    @State private var name: String = ""
    @State private var initialBalanceString: String = ""
    @State private var isNegative = false
    @State private var type: AssetType = .bankAccount
    @State private var showDeleteConfirmation = false

    private var parsedBalance: Decimal? {
        guard !initialBalanceString.isEmpty else { return nil }
        let normalized = initialBalanceString.normalizedAmountInput
        return Decimal(string: normalized)
    }

    /// An existing asset's operations come on top of this amount, so it isn't what it's worth today.
    private var balanceTitle: LocalizedStringKey {
        if asset != nil { return "Starting Balance" }
        return type.isDebt && isNegative ? "Amount owed" : "Current Balance"
    }

    /// Picking a debt starts below zero; the plus/minus button still changes the sign.
    private var typeSelection: Binding<AssetType> {
        Binding(
            get: { type },
            set: { newType in
                type = newType
                isNegative = newType.isDebt
            }
        )
    }

    private var isAtFreeLimit: Bool {
        asset == nil && allAssets.count >= Store.freeAssetLimit
    }

    var body: some View {
        Group {
            if (wasAtFreeLimit ?? isAtFreeLimit) && !store.unlocksPro {
                PaywallView(store: store, context: .assetLimit, dismissOnUnlock: false)
            } else {
                editor
            }
        }
        .onAppear {
            if wasAtFreeLimit == nil { wasAtFreeLimit = isAtFreeLimit }
        }
    }

    private var editor: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    AssetFormFields(
                        type: typeSelection,
                        balanceString: $initialBalanceString,
                        name: $name,
                        isNegative: isNegative,
                        balanceTitle: balanceTitle,
                        currencyCode: currencyCode,
                        focusedField: $focusedField,
                        onToggleSign: { isNegative.toggle() }
                    )

                    if let asset {
                        Button(role: .destructive) {
                            showDeleteConfirmation = true
                        } label: {
                            Label("Delete", systemImage: "trash")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .buttonBorderShape(.capsule)
                        .controlSize(.large)
                        .tint(.red)
                        .padding(.horizontal, 24)
                        .confirmationDialog("Are you sure you want to delete?", isPresented: $showDeleteConfirmation, titleVisibility: .visible) {
                            Button("Delete", role: .destructive) { deleteAsset(asset: asset) }
                        }
                    }
                }
                .padding(.vertical, 16)
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(asset == nil ? "Add asset" : "Edit asset")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }

                ToolbarItem(placement: .topBarTrailing) {
                    if #available(iOS 26, *) {
                        Button(role: .confirm) {
                            save()
                        } label: {
                            Label("Save", systemImage: "checkmark")
                        }
                        .disabled(parsedBalance == nil)
                    } else {
                        Button {
                            save()
                        } label: {
                            Label("Save", systemImage: "checkmark")
                        }
                        .disabled(parsedBalance == nil)
                    }
                }

                ToolbarItem(placement: .keyboard) {
                    Button {
                        focusedField = .none
                    } label: {
                        Label("Hide keyboard", systemImage: "keyboard.chevron.compact.down")
                    }
                }
            }
            .onAppear() {
                UITextField.appearance().clearButtonMode = .never
                if asset == nil { focusedField = .balance }

                if let asset = asset {
                    name = asset.name
                    initialBalanceString = NSDecimalNumber(decimal: abs(asset.initialBalance)).stringValue
                    isNegative = asset.initialBalance < 0
                    type = asset.type
                }
            }
        }
        .savesWhenClosed()
    }

    private func save() {
        // The name is optional: an empty one becomes the type's name.
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let name = trimmed.isEmpty ? type.displayName : trimmed

        var balance = parsedBalance ?? .zero
        if isNegative && balance > 0 {
            balance = balance * -1
        }

        if let asset = asset {
            asset.name = name
            asset.initialBalance = balance
            asset.type = type
            dismiss()
            return
        }

        let newAsset = Asset(name: name, type: type, initialBalance: balance)
        modelContext.insert(newAsset)
        dismiss()
    }

    private func deleteAsset(asset: Asset) {
        modelContext.delete(asset)
        dismiss()
    }
}

#Preview {
    EditAssetView(asset: Asset(name: "Bank", type: .bankAccount, initialBalance: 100))
        .modelContainer(for: Asset.self, inMemory: true)
        .environment(Store())
}
