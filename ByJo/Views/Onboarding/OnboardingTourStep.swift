//
//  OnboardingTourStep.swift
//  ByJo
//

import SwiftUI

/// Second screen: four short pages that show how ByJo saves work.
struct OnboardingTourStep: View {
    let currencyCode: CurrencyCode
    let onFinish: () -> Void

    @State private var page: Page = .autoLog

    private enum Page: Int, CaseIterable {
        case autoLog, recurring, charts, widgets

        var title: LocalizedStringKey {
            switch self {
            case .autoLog: "Pay, and it's logged"
            case .recurring: "Never forget a bill"
            case .charts: "See where your money goes"
            case .widgets: "Your money at a glance"
            }
        }

        var message: LocalizedStringKey {
            switch self {
            case .autoLog: "Pay with a tap and ByJo can log the shop and the amount. You set it up once in Shortcuts, whenever you like."
            case .recurring: "Enter rent, salary and subscriptions once. ByJo reminds you when each one is due and gets it ready to add."
            case .charts: "Follow your net worth over time and see what you spend on. Tap or drag a chart to check any day."
            case .widgets: "Put your net worth, spending and goals on your Home Screen, and check them without opening the app."
            }
        }

        var isPro: Bool { self != .autoLog }
    }

    private var isLastPage: Bool { page == Page.allCases.last }

    var body: some View {
        TabView(selection: $page) {
            ForEach(Page.allCases, id: \.self) { item in
                pageView(item)
                    .tag(item)
            }
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        .background(KeyboardDismissOnAppear())
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 20) {
                pageDots

                Button {
                    if let next = Page(rawValue: page.rawValue + 1) {
                        withMotionAnimation { page = next }
                    } else {
                        onFinish()
                    }
                } label: {
                    Text("Continue")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .controlSize(.large)
            }
            .pageColumn()
            .padding(.horizontal, 24)
            .padding(.top, 8)
            .padding(.bottom, 8)
            .background { BottomBarFade() }
        }
        .navigationBarTitleDisplayMode(.inline)
    }

    private func pageView(_ item: Page) -> some View {
        // Scrolls on small phones and at large text sizes.
        ScrollView(showsIndicators: false) {
            VStack(spacing: 28) {
                scene(item)
                    .frame(maxWidth: 440)

                VStack(spacing: 10) {
                    if item.isPro { ProBadge() }

                    Text(item.title)
                        .font(.title.bold())
                        .accessibilityAddTraits(.isHeader)

                    Text(item.message)
                        .font(.body)
                        .foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.center)
            }
            .pageColumn()
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
        }
        .centersShortPage()
    }

    @ViewBuilder
    private func scene(_ item: Page) -> some View {
        // Only the page on screen plays, so each scene starts from its beginning.
        let isPlaying = item == page
        switch item {
        case .autoLog: AutoLogScene(currencyCode: currencyCode, isPlaying: isPlaying)
        case .recurring: RecurringScene(currencyCode: currencyCode, isPlaying: isPlaying)
        case .charts: ChartScene(currencyCode: currencyCode, isPlaying: isPlaying)
        case .widgets: WidgetsScene(currencyCode: currencyCode, isPlaying: isPlaying)
        }
    }

    private var pageDots: some View {
        HStack(spacing: 6) {
            ForEach(Page.allCases, id: \.self) { item in
                Capsule()
                    .fill(item == page ? Color.accentColor : Color(.tertiaryLabel))
                    .frame(width: item == page ? 22 : 7, height: 7)
            }
        }
        .motionAnimation(.snappy, value: page)
        .accessibilityHidden(true)
    }
}

#Preview {
    NavigationStack {
        OnboardingTourStep(currencyCode: .eur, onFinish: {})
    }
}
