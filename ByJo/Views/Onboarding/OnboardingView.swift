//
//  OnboardingView.swift
//  ByJo
//
//  Created by Giuseppe Cosenza on 30/06/26.
//

import SwiftUI
import SwiftData

// MARK: - Navigation Step

private enum OnboardingStep: Hashable {
    case tour
    case firstAsset
    case plans
}

// MARK: - Root Container

/// First-run flow: Welcome → feature tour → first asset → ByJo Pro plans, where the user
/// can start the trial or continue on the free plan.
struct OnboardingView: View {
    @Environment(\.modelContext) private var modelContext
    @AppStorage("currencyCode") var currencyCode: CurrencyCode = .usd
    @AppStorage("whatsNewVersion") private var whatsNewVersion: String = ""
    var store: Store
    var onComplete: () -> Void

    /// Not empty for someone who reinstalled and whose data came back from iCloud.
    @Query private var assets: [Asset]
    /// The asset made in this onboarding.
    @State private var firstAsset: Asset?
    @State private var path: [OnboardingStep] = []
    @State private var didDetectCurrency = false
    @State private var assetName = ""
    @State private var assetType: AssetType = .bankAccount
    @State private var assetBalance: Decimal? = nil

    var body: some View {
        NavigationStack(path: $path) {
            OnboardingWelcomeStep(currencyCode: currencyCode) { path.append(.tour) }
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: OnboardingStep.self) { step in
                    switch step {
                    case .tour:
                        OnboardingTourStep(currencyCode: currencyCode, onFinish: showFirstAsset)
                    case .firstAsset:
                        OnboardingAssetStep(
                            name: $assetName,
                            type: $assetType,
                            balance: $assetBalance,
                            currencyCode: $currencyCode,
                            onContinue: {
                                saveFirstAsset()
                                showPlans()
                            }
                        )
                    case .plans:
                        OnboardingPlansStep(store: store, onFinish: finish)
                    }
                }
        }
        .onAppear(perform: detectCurrency)
        // Purchased here, or a returning subscriber whose entitlement just loaded.
        // Not from the first screens: a returning subscriber still sees the tour and adds an asset.
        .onChange(of: store.isPro) { _, isPro in
            if isPro, path.last == .plans { finish() }
        }
        // iCloud brought the user's assets back while they were about to add a "first" one.
        .onChange(of: assets.isEmpty) { _, isEmpty in
            if !isEmpty, firstAsset == nil, assetBalance == nil, path.last == .firstAsset { showPlans() }
        }
    }

    /// There's no way to skip the asset step, so whoever already has assets doesn't see it.
    private func showFirstAsset() {
        if assets.isEmpty || firstAsset != nil { path.append(.firstAsset) } else { showPlans() }
    }

    /// Someone who already has Pro has nothing to choose.
    private func showPlans() {
        if store.isPro { finish() } else { path.append(.plans) }
    }

    private func finish() {
        ensureDefaultCategory()
        // A new install has nothing to catch up on.
        whatsNewVersion = WhatsNewView.release
        try? modelContext.save()
        onComplete()
    }

    /// Starts from the currency of the user's region; they can change it on the asset step.
    private func detectCurrency() {
        guard !didDetectCurrency else { return }
        didDetectCurrency = true
        if let identifier = Locale.current.currency?.identifier,
           let detected = CurrencyCode(rawValue: identifier) {
            currencyCode = detected
        }
    }

    // MARK: - SwiftData

    private func saveFirstAsset() {
        let trimmed = assetName.trimmingCharacters(in: .whitespacesAndNewlines)
        let name = trimmed.isEmpty ? assetType.displayName : trimmed
        let finalBalance: Decimal = {
            guard let b = assetBalance else { return 0 }
            return assetType.isDebt ? -abs(b) : abs(b)
        }()

        // Going back and saving again updates the same asset instead of adding a second one.
        // Never one found by name: it could be the user's own, just back from iCloud.
        if let firstAsset {
            firstAsset.name = name
            firstAsset.type = assetType
            firstAsset.initialBalance = finalBalance
        } else {
            let asset = Asset(name: name, type: assetType, initialBalance: finalBalance)
            modelContext.insert(asset)
            firstAsset = asset
        }
        ensureDefaultCategory()
    }

    /// Operations need a category, so a "General" one is there from the start.
    private func ensureDefaultCategory() {
        let descriptor = FetchDescriptor<CategoryOperation>(predicate: #Predicate { $0.name == "General" })
        if (try? modelContext.fetch(descriptor))?.first == nil {
            modelContext.insert(CategoryOperation(name: "General"))
        }
    }
}

#Preview {
    OnboardingView(store: Store(), onComplete: {})
        .modelContainer(for: Asset.self, inMemory: true)
}
