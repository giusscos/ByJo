//
//  OnboardingWelcomeStep.swift
//  ByJo
//

import SwiftUI

/// First screen: shows what ByJo gives you (one net worth across everything you own
/// and owe) instead of describing it.
struct OnboardingWelcomeStep: View {
    let currencyCode: CurrencyCode
    let onStart: () -> Void

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var appeared = false
    @State private var wealth = SampleWealth()

    private struct SampleRow: Identifiable {
        let id: Int
        let name: LocalizedStringKey
        let icon: String
        let color: Color
        let amount: Int
    }

    private var rows: [SampleRow] {
        [
            SampleRow(id: 0, name: "Savings", icon: "building.columns.fill", color: .blue, amount: wealth.savings),
            SampleRow(id: 1, name: "Investments", icon: "chart.line.uptrend.xyaxis", color: .green, amount: wealth.investments),
            SampleRow(id: 2, name: "Car loan", icon: "car.fill", color: .red, amount: wealth.loan)
        ]
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 32) {
                Image(.appLogo)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 72, height: 72)
                    .accessibilityHidden(true)
                    // The page is centered on wide screens, and the open Duo is short.
                    .padding(.top, horizontalSizeClass == .regular ? 8 : 40)
                    .onboardingAppear(appeared, delay: 0)

                previewCard
                    .onboardingAppear(appeared, delay: 0.05)

                VStack(spacing: 12) {
                    Text("Your whole net worth.\nPrivate.")
                        .font(.largeTitle.bold())
                        .multilineTextAlignment(.center)

                    Text("No sign-up, no bank login. Your data stays on your devices and in your own iCloud.")
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 16)
                }
                .onboardingAppear(appeared, delay: 0.18)
            }
            .pageColumn()
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .centersShortPage()
        .background(KeyboardDismissOnAppear())
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Button(action: onStart) {
                Text("Get Started")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
            .pageColumn()
            .padding(.horizontal, 24)
            .padding(.top, 8)
            .padding(.bottom, 8)
            .background { BottomBarFade() }
            .onboardingAppear(appeared, delay: 0.30)
        }
        .onAppear { appeared = true }
    }

    private var previewCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Net Worth")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                AdaptiveStack(verticalAlignment: .firstTextBaseline, spacing: 10) {
                    RollingAmount(amount: Double(wealth.netWorth), currencyCode: currencyCode)
                        .scaledFont(size: 40, weight: .bold, design: .rounded, maxSize: 72)
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                    SampleChange(change: wealth.change, currencyCode: currencyCode)
                }
            }

            VStack(alignment: .leading, spacing: 12) {
                ForEach(rows) { row in
                    AdaptiveStack(spacing: 12) {
                        HStack(spacing: 12) {
                            Image(systemName: row.icon)
                                .font(.subheadline)
                                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                                .foregroundStyle(.white)
                                .frame(width: 32, height: 32)
                                .background(row.color.gradient, in: RoundedRectangle(cornerRadius: 8))
                            Text(row.name)
                                .font(.subheadline.weight(.medium))
                        }
                        Spacer(minLength: 0)
                        RollingAmount(amount: Double(row.amount), currencyCode: currencyCode)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(row.amount < 0 ? .red : .primary)
                    }
                }
            }
        }
        .moving($wealth)
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 24))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Example of a net worth made of savings, investments and a car loan"))
    }
}

#Preview {
    OnboardingWelcomeStep(currencyCode: .usd, onStart: {})
}
