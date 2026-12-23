//
//  WhatsNewView.swift
//  ByJo
//
//  Created by Giuseppe Cosenza on 06/07/26.
//

import SwiftUI

private struct WhatsNewFeature: Identifiable {
    let icon: String
    let color: Color
    let title: LocalizedStringKey
    let description: LocalizedStringKey
    var isPro = false

    var id: String { icon }
}

private let features: [WhatsNewFeature] = [
    WhatsNewFeature(
        icon: "lock.fill",
        color: .blue,
        title: "App Lock",
        description: "Keep your finances private with Face ID, Touch ID or your passcode. Turn it on in Settings."
    ),
    WhatsNewFeature(
        icon: "hand.draw.fill",
        color: .orange,
        title: "Touch Your Charts",
        description: "Tap or drag a chart to see exact amounts and dates."
    ),
    WhatsNewFeature(
        icon: "square.grid.2x2.fill",
        color: .indigo,
        title: "Everything Within Reach",
        description: "Add, transfer and set goals right under your net worth. The rest now lives in Settings."
    ),
    WhatsNewFeature(
        icon: "chart.line.uptrend.xyaxis",
        color: .green,
        title: "Import Past Balances",
        description: "Bring your net worth spreadsheet into ByJo and see your history from the first date.",
        isPro: true
    )
]

struct WhatsNewView: View {
    /// The release these features belong to. Users who have seen it, and new installs
    /// (which have nothing to catch up on), skip the sheet.
    static let release = "1.1.11"

    @Environment(Store.self) private var store
    @State private var showReview = false

    var onDismiss: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                header

                VStack(alignment: .leading, spacing: 24) {
                    ForEach(features) { feature in
                        FeatureRow(feature: feature, showsProBadge: feature.isPro && !store.unlocksPro)
                    }
                }

                reviewCard
            }
            .frame(maxWidth: 520)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 24)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Button(action: onDismiss) {
                Text("Continue")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
            .frame(maxWidth: 520)
            .padding(.horizontal, 24)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity)
            .background { BottomBarFade() }
        }
        .sheet(isPresented: $showReview) {
            ReviewInviteView()
        }
    }

    private var header: some View {
        VStack(spacing: 12) {
            Image(.appLogo)
                .resizable()
                .scaledToFit()
                .frame(width: 56, height: 56)
                .accessibilityHidden(true)

            Text("What's New in ByJo")
                .font(.largeTitle.bold())
                .accessibilityAddTraits(.isHeader)

            Text("Here's everything that's new and improved.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center)
    }

    /// The review sheet opens only from here, never by itself: App Review rejects custom
    /// prompts (guideline 5.6.1), and the system's own one is asked for in `HomeView`.
    private var reviewCard: some View {
        Button {
            showReview = true
        } label: {
            HStack(spacing: 16) {
                Image(systemName: "star.fill")
                    .font(.title3)
                    .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                    .foregroundStyle(.yellow)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Help others find ByJo")
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Text("A short review makes a real difference.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.leading)

                Spacer(minLength: 0)

                Image(systemName: "chevron.forward")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
            .padding(16)
            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 20))
            .contentShape(RoundedRectangle(cornerRadius: 20))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Feature Row

private struct FeatureRow: View {
    let feature: WhatsNewFeature
    let showsProBadge: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: feature.icon)
                .font(.title3.weight(.semibold))
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                .foregroundStyle(.white)
                .frame(width: 48, height: 48)
                .background(feature.color.gradient, in: RoundedRectangle(cornerRadius: 12))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                AdaptiveStack(spacing: 8) {
                    Text(feature.title)
                        .font(.headline)
                    if showsProBadge { ProBadge() }
                }

                Text(feature.description)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    WhatsNewView(onDismiss: {})
        .environment(Store())
}
