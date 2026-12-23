//
//  OnboardingAssetStep.swift
//  ByJo

import SwiftUI
import UIKit

/// Third screen: what it is and what it's worth. Everything needed stays above the keyboard.
struct OnboardingAssetStep: View {
    @Binding var name: String
    @Binding var type: AssetType
    @Binding var balance: Decimal?
    @Binding var currencyCode: CurrencyCode
    let onContinue: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @FocusState private var focusedField: AssetFormField?
    @State private var appeared = false
    @State private var balanceString = ""

    private var parsedBalance: Decimal? {
        guard !balanceString.isEmpty else { return nil }
        return Decimal(string: balanceString.normalizedAmountInput)
    }

    var body: some View {
        ScrollViewReader { proxy in
            content
                .onChange(of: focusedField) { _, field in
                    guard field == .name else { return }
                    // The letter keyboard is taller than the number pad: once it's up, bring the
                    // whole name box back above the Continue button.
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                        withMotionAnimation { proxy.scrollTo(Self.formID, anchor: .bottom) }
                    }
                }
        }
    }

    private static let formID = "form"

    private var content: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                VStack(spacing: 6) {
                    // One line, so longer languages keep the name box above the button too.
                    Text("Add Your First Asset")
                        .font(.title.bold())
                        .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                        .minimumScaleFactor(0.7)
                    Text("Track a bank account, savings, investments, or anything of value.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
                .onboardingAppear(appeared, delay: 0.05)

                // A debt is typed as a plain amount and saved below zero.
                AssetFormFields(
                    type: $type,
                    balanceString: $balanceString,
                    name: $name,
                    isNegative: type.isDebt,
                    balanceTitle: type.isDebt ? "Amount owed" : "Current Balance",
                    currencyCode: currencyCode,
                    focusedField: $focusedField,
                    currencySelection: $currencyCode
                )
                .padding(.bottom, 8)
                .id(Self.formID)
                .onboardingAppear(appeared, delay: 0.14)
            }
            // The form has its own side margins (24): its boxes end up as wide as the button.
            .pageColumn(568)
            .padding(.vertical, 8)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(KeyboardDismissOnAppear())
        // Follows the keyboard, so the way forward is always visible.
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Button(action: onContinue) {
                Text("Continue")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
            .disabled(parsedBalance == nil)
            .pageColumn()
            .padding(.horizontal, 24)
            .padding(.top, 8)
            .padding(.bottom, 12)
            .background { BottomBarFade() }
        }
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: balanceString) { _, _ in balance = parsedBalance }
        .onAppear {
            UITextField.appearance().clearButtonMode = .never
            appeared = true
            // The balance is the only required field, so start there. Not on iPad, where the
            // number pad is a popover that covers the form.
            guard UIDevice.current.userInterfaceIdiom != .pad else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { focusedField = .balance }
        }
        .onDisappear { focusedField = nil }
    }
}
