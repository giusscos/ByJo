//
//  OnboardingPlansStep.swift
//  ByJo
//

import SwiftData
import SwiftUI

/// Last onboarding screen: the net worth the user just set up, ByJo Pro's plans, and a
/// way to keep going on the free plan.
struct OnboardingPlansStep: View {
    var store: Store
    /// Closes onboarding, with Pro or on the free plan.
    let onFinish: () -> Void

    @AppStorage("currencyCode") private var currencyCode: CurrencyCode = .usd
    @Query private var assets: [Asset]
    @State private var selectedPlanID = ""
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Counts up from zero to the real net worth once. It's the user's own money, so it
    /// never moves at random like the samples do.
    @State private var hasCountedUp = false

    private var netWorth: Decimal {
        assets.reduce(0) { $0 + $1.calculateCurrentBalance() }
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 24) {
                if !assets.isEmpty {
                    netWorthCard
                }

                VStack(spacing: 8) {
                    Text("ByJo Pro")
                        .font(.largeTitle.bold())
                    Text("Every account, goal and widget, with no limits.")
                        .font(.body)
                        .foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.center)

                if store.yearlyProduct != nil || store.weeklyProduct != nil || store.lifetimeProduct != nil {
                    PlanPicker(store: store, selectedID: $selectedPlanID)
                } else if store.isLoading {
                    ProgressView()
                }

                // At accessibility text sizes the purchase bar scrolls with the plans,
                // so a pinned bar can't cover most of the screen.
                if dynamicTypeSize.isAccessibilitySize {
                    purchaseBar
                }

                ProFeatureList()
                    .padding(16)
                    .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
            }
            .pageColumn()
            .padding(24)
        }
        .centersShortPage()
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if !dynamicTypeSize.isAccessibilitySize {
                purchaseBar
                    .pageColumn()
                    .padding(.horizontal, 24)
                    .padding(.top, 12)
                    .padding(.bottom, 8)
                    .background { BottomBarFade() }
            }
        }
        .navigationBarBackButtonHidden(true)
        .onAppear {
            if selectedPlanID.isEmpty { selectedPlanID = store.yearlyProductId }
            withAnimation(.easeOut(duration: 1.2).delay(0.35)) { hasCountedUp = true }
        }
    }

    private var purchaseBar: some View {
        VStack(spacing: 12) {
            PlanPurchaseButton(store: store, selectedID: selectedPlanID, onPurchased: onFinish)

            Button(action: onFinish) {
                Text("Continue for free")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderless)

            PaywallLegalFooter(store: store, onRestored: onFinish)
        }
    }

    /// Shows what the user already built, so the plans unlock something that is theirs.
    private var netWorthCard: some View {
        VStack(spacing: 6) {
            Label("Your net worth is ready", systemImage: "checkmark.seal.fill")
                .font(.subheadline)
                .fontWeight(.semibold)
                .foregroundStyle(Color.accentColor)

            CountingAmount(amount: hasCountedUp || reduceMotion ? NSDecimalNumber(decimal: netWorth).doubleValue : 0, currencyCode: currencyCode)
                .scaledFont(size: 40, weight: .bold, design: .rounded, maxSize: 72)
                .minimumScaleFactor(0.5)
                .lineLimit(1)
                .accessibilityLabel(Text(verbatim: netWorth.accessibilityCurrency(currencyCode)))

            Text("Tracked assets: \(assets.count)")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
        .padding(.horizontal, 16)
        .background(
            LinearGradient(
                colors: [Color.accentColor.opacity(0.18), Color.accentColor.opacity(0.06)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 20)
        )
    }
}

/// Shows every amount between two values while it animates.
private struct CountingAmount: View, Animatable {
    var amount: Double
    let currencyCode: CurrencyCode

    var animatableData: Double {
        get { amount }
        set { amount = newValue }
    }

    var body: some View {
        Text(amount, format: .currency(code: currencyCode.rawValue))
            .monospacedDigit()
    }
}

#Preview {
    NavigationStack {
        OnboardingPlansStep(store: Store(), onFinish: {})
    }
    .modelContainer(for: Asset.self, inMemory: true)
}
