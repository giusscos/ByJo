//
//  HomeView.swift
//  ByJo
//
//  Created by Giuseppe Cosenza on 04/11/24.
//

import StoreKit
import SwiftData
import SwiftUI
import TipKit

struct HomeView: View {
    enum ActiveSheet: String, Identifiable {
        case createOperation
        case createAsset
        case createGoal
        case createCategory
        case swapAssetOperation
        case settings
        case walletShortcut
        case proCharts

        var id: String { rawValue }
    }
    
    @Environment(\.requestReview) private var requestReview
    @Environment(Store.self) private var store
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var homeWidth: CGFloat = 0

    @AppStorage("currencyCode") var currencyCode: CurrencyCode = .usd
    @AppStorage("compactNumber") var compactNumber: Bool = true
    @AppStorage("homeSectionOrder") var sectionOrderString: String = HomeSection.defaultOrderString
    @AppStorage("homeSectionHidden") var sectionHiddenString: String = ""
    @AppStorage("whatsNewVersion") var whatsNewVersion: String = ""
    @AppStorage("showApplePayShortcutBanner") var showWalletShortcutBanner: Bool = true
    @AppStorage("lastReviewRequestedVersion") private var lastReviewRequestedVersion: String = ""

    @State private var showWhatsNew: Bool = false

    @Query var assets: [Asset]
    
    @Query(sort: \AssetOperation.date, order: .reverse) var operations: [AssetOperation]
    
    @Query(sort: \CategoryOperation.name, order: .reverse) var categories: [CategoryOperation]
    
    @State var activeSheet: ActiveSheet?

    private let addOperationTip = AddOperationTip()

    var netWorth: Decimal {
        assets.reduce(Decimal(0)) { $0 + $1.calculateCurrentBalance() }
    }

    var visibleSections: [HomeSection] {
        let hidden = Set(sectionHiddenString.split(separator: ",").compactMap { HomeSection(rawValue: String($0)) })
        let ordered = sectionOrderString.split(separator: ",").compactMap { HomeSection(rawValue: String($0)) }
        let missing = HomeSection.allCases.filter { s in !ordered.contains(s) }
        return (ordered + missing).filter { !hidden.contains($0) }
    }

    @ViewBuilder
    private func sectionView(for section: HomeSection) -> some View {
        switch section {
        case .goals:            GoalListStackView()
        case .monthSummary:     FinancialSummaryWidgetView()
        case .spendmeter:       SaveToSpendGaugeView()
        case .recurring:        RecurringOperationWidgetView()
        case .category:         CategoryWidgetView()
        case .savingsRate:      SavingsRateWidgetView()
        case .topExpenses:      TopExpensesWidgetView()
        case .assetAllocation:  AssetAllocationWidgetView()
        case .expenseBreakdown: ExpenseBreakdownWidgetView()
        case .netWorthHistory:  NetWorthHistoryWidgetView()
        case .spendingTrends:   SpendingTrendsWidgetView()
        case .savingsRateTrend: SavingsRateTrendWidgetView()
        case .budgetProgress:   BudgetProgressWidgetView()
        case .debtPayoff:       DebtPayoffWidgetView()
        }
    }

    /// Asks once per version, just after the user logged something, and never over a sheet,
    /// What's New or the lock screen. If one is up, the next logged operation tries again.
    private func requestReviewIfAppropriate() async {
        let currentVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
        guard lastReviewRequestedVersion != currentVersion,
              operations.count >= 3 else { return }
        // Lets the editor finish closing.
        try? await Task.sleep(for: .seconds(1.5))
        guard lastReviewRequestedVersion != currentVersion,
              activeSheet == nil, !showWhatsNew, !AppLock.shared.isLocked else { return }
        requestReview()
        lastReviewRequestedVersion = currentVersion
    }

    // MARK: - Layouts

    /// iPhone and the folded iPhone Duo: one list of cards.
    private var compactHome: some View {
        List {
            Section {
                if assets.isEmpty {
                    emptyState
                } else {
                    quickActions
                        .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
                        .listRowBackground(Color.clear)
                }
            }

            if showWalletShortcutBanner {
                WalletShortcutBannerView {
                    activeSheet = .walletShortcut
                }
            }

            ForEach(visibleSections) { section in
                if section.isPro && !store.unlocksPro {
                    sectionView(for: section)
                        .proLockedCard(title: section.title) { activeSheet = .proCharts }
                } else {
                    sectionView(for: section)
                }
            }
        }
    }

    /// iPad and the unfolded iPhone Duo: the same cards in columns (two, or three when there is room),
    /// in the user's section order, instead of one list stretched across the screen.
    private var wideHome: some View {
        // One column at accessibility text sizes, so large text isn't squeezed into narrow cards.
        let columns = dynamicTypeSize.isAccessibilitySize ? 1 : (homeWidth >= 1100 ? 3 : 2)
        let sections = Array(visibleSections.enumerated())
        return ScrollView {
            VStack(spacing: 16) {
                if assets.isEmpty {
                    emptyState
                        .homeCard()
                } else {
                    quickActions
                        .frame(maxWidth: 560)
                        .padding(.vertical, 8)
                }

                if showWalletShortcutBanner {
                    WalletShortcutBannerView {
                        activeSheet = .walletShortcut
                    }
                    .homeCard()
                }

                HStack(alignment: .top, spacing: 16) {
                    ForEach(0..<columns, id: \.self) { column in
                        LazyVStack(spacing: 16) {
                            ForEach(sections.filter { $0.offset % columns == column }, id: \.element.id) { _, section in
                                homeCard(for: section)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
        .background(Color(.systemGroupedBackground))
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { homeWidth = $0 }
    }

    @ViewBuilder
    private func homeCard(for section: HomeSection) -> some View {
        if section.isPro && !store.unlocksPro {
            cardContent(for: section)
                .homeCardPadding()
                .proLockedCard(title: section.title) { activeSheet = .proCharts }
                .homeCardBackground()
        } else {
            cardContent(for: section)
                .homeCard()
        }
    }

    /// One container per section, so a section with several list rows (like Goals) stays one card,
    /// and plain buttons so tappable titles keep their colors outside a List.
    private func cardContent(for section: HomeSection) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            sectionView(for: section)
        }
        .buttonStyle(.plain)
    }

    private var emptyState: some View {
        EmptyStateView(
            icon: "chart.line.uptrend.xyaxis",
            title: "Start tracking your money",
            message: "Add your assets, then log income and expenses to see your net worth and monthly progress.",
            actionTitle: "Add asset"
        ) {
            activeSheet = .createAsset
        }
    }

    private var quickActions: some View {
        QuickActionsRow(actions: [
            QuickAction(id: "operation", title: "Operation", accessibilityTitle: "Add operation", icon: "plus", isProminent: true, tip: addOperationTip, action: addOperation),
            QuickAction(id: "swap", title: "Move money", accessibilityTitle: "Transfer Between Assets", icon: "arrow.left.arrow.right", isEnabled: assets.count > 1) { activeSheet = .swapAssetOperation },
            QuickAction(id: "asset", title: "Asset", accessibilityTitle: "Add asset", icon: "building.columns.fill") { activeSheet = .createAsset },
            QuickAction(id: "goal", title: "Goal", accessibilityTitle: "Add goal", icon: "target") { activeSheet = .createGoal }
        ])
    }

    /// Operations need a category, so without one that comes first.
    private func addOperation() {
        activeSheet = categories.isEmpty ? .createCategory : .createOperation
    }

    var body: some View {
        NavigationStack {
            Group {
                if horizontalSizeClass == .regular {
                    wideHome
                } else {
                    compactHome
                }
            }
            .navigationTitle(netWorth.formatted(compactNumber
                ? .currency(code: currencyCode.rawValue).notation(.compactName)
                : .currency(code: currencyCode.rawValue)))
            .navigationBarTitleDisplayMode(.large)
            .onAppear {
                AddOperationTip.isReady = !assets.isEmpty && !categories.isEmpty && operations.isEmpty
                WidgetDataBridge.update(assets: assets, currencyCode: currencyCode, compactNumber: compactNumber)
                if whatsNewVersion != WhatsNewView.release {
                    showWhatsNew = true
                    whatsNewVersion = WhatsNewView.release
                }
            }
            .onChange(of: assets) { _, new in
                AddOperationTip.isReady = !new.isEmpty && !categories.isEmpty && operations.isEmpty
                WidgetDataBridge.update(assets: new, currencyCode: currencyCode, compactNumber: compactNumber)
            }
            .onChange(of: categories) { _, new in
                AddOperationTip.isReady = !assets.isEmpty && !new.isEmpty && operations.isEmpty
            }
            .onChange(of: operations) { old, new in
                AddOperationTip.isReady = !assets.isEmpty && !categories.isEmpty && new.isEmpty
                WidgetDataBridge.update(assets: assets, currencyCode: currencyCode, compactNumber: compactNumber)
                if new.count > old.count {
                    Task { await requestReviewIfAppropriate() }
                }
            }
            .toolbar {
                // Stays in reach once the row under the net worth has scrolled away.
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: addOperation) {
                        VersionedLabel(title: "Add operation", newSystemImage: "plus", oldSystemImage: "plus.circle.fill")
                    }
                    .disabled(assets.isEmpty)
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        activeSheet = .settings
                    } label: {
                        Label("Settings", systemImage: "gearshape")
                    }
                }
            }
            .fullScreenCover(isPresented: $showWhatsNew) {
                WhatsNewView {
                    showWhatsNew = false
                }
            }
            .sheet(item: $activeSheet) { sheet in
                switch sheet {
                    case .createOperation:
                        // Starts from the account and category used last.
                        if let asset = operations.first(where: \.isCashFlow)?.asset ?? assets.first,
                           let category = operations.first(where: \.isCashFlow)?.category ?? categories.first {
                            EditAssetOperationView(asset: asset, category: category)
                        }
                    case .createAsset:
                        EditAssetView()
                    case .createGoal:
                        if let asset = assets.first {
                            EditGoalView(asset: asset)
                        }
                    case .createCategory:
                        CategoryOperationView()
                    case .swapAssetOperation:
                        if assets.count > 1, let assetFrom = assets.first, let assetTo = assets.last {
                            AssetAmountSwapView(assetFrom: assetFrom, assetTo: assetTo)
                        }
                    case .settings:
                        SettingsView()
                    case .walletShortcut:
                        WalletShortcutSetupView()
                    case .proCharts:
                        PaywallView(store: store, context: .charts)
                }
            }
        }
    }
}

#Preview {
    HomeView()
        .environment(Store())
}

private extension View {
    /// A Home section drawn as a standalone card (wide layout), matching the list's inset-grouped cells.
    func homeCard() -> some View {
        homeCardPadding().homeCardBackground()
    }

    func homeCardPadding() -> some View {
        padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    func homeCardBackground() -> some View {
        background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
    }
}
