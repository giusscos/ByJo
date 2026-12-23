//
//  SettingsView.swift
//  ByJo
//

import StoreKit
import SwiftData
import SwiftUI

/// Everything that is set once rather than used every day. Opened from Home.
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.modelContext) private var modelContext
    @Environment(Store.self) private var store

    @AppStorage("currencyCode") private var currencyCode: CurrencyCode = .usd
    @AppStorage("compactNumber") private var compactNumber: Bool = true

    @State private var paywall: PaywallView.Context?
    @State private var showWhatsNew = false
    @State private var showManageSubscription = false
    #if DEBUG
    @State private var showResetConfirmation = false
    #endif

    private static let privacyURL = URL(string: "https://by-jo.com/privacy")!

    private var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
    }

    var body: some View {
        NavigationStack {
            List {
                proSection
                preferencesSection
                manageSection
                AppLockSettingsSection()
                dataSection
                aboutSection
                #if DEBUG
                debugSection
                #endif
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .sheet(item: $paywall) { context in
                PaywallView(store: store, context: context)
            }
            .fullScreenCover(isPresented: $showWhatsNew) {
                WhatsNewView { showWhatsNew = false }
            }
            .manageSubscriptionsSheet(isPresented: $showManageSubscription)
        }
    }

    // MARK: - Sections

    @ViewBuilder
    private var proSection: some View {
        if store.isPro {
            Section {
                HStack(spacing: 14) {
                    logo
                    VStack(alignment: .leading, spacing: 2) {
                        Text("ByJo Pro")
                            .font(.headline)
                        Text("Everything is unlocked. Thank you!")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                .accessibilityElement(children: .combine)

                if store.hasSubscription {
                    Button("Manage Subscription") { showManageSubscription = true }
                }
            }
        } else if !store.isLoading {
            Section {
                Button {
                    paywall = .upgrade
                } label: {
                    HStack(spacing: 14) {
                        logo
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Upgrade to ByJo Pro")
                                .font(.headline)
                                .foregroundStyle(Color.primary)
                            Text("Every account, goal and widget, with no limits.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.leading)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.forward")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.tertiary)
                            .accessibilityHidden(true)
                    }
                    .contentShape(Rectangle())
                }
                RestorePurchasesButton(store: store)
            }
        }
    }

    private var logo: some View {
        Image(.appLogo)
            .resizable()
            .scaledToFit()
            .frame(width: 48, height: 48)
            .accessibilityHidden(true)
    }

    private var preferencesSection: some View {
        Section("Preferences") {
            NavigationLink {
                CurrencySettingsView()
            } label: {
                LabeledContent {
                    Text(verbatim: currencyCode.rawValue)
                } label: {
                    SettingsLabel("Currency", icon: "banknote.fill", color: .green)
                }
            }

            Toggle(isOn: $compactNumber.animation()) {
                SettingsLabel("Short amounts", icon: "number", color: .blue)
            }

            NavigationLink {
                CustomizeHomeView(isPushed: true)
            } label: {
                SettingsLabel("Customize Home", icon: "slider.horizontal.3", color: .indigo)
            }
        }
    }

    private var manageSection: some View {
        Section("Manage") {
            NavigationLink {
                CategoryOperationView(isPushed: true)
            } label: {
                SettingsLabel("Categories", icon: "tag.fill", color: .orange)
            }

            NavigationLink {
                GoalListView()
            } label: {
                SettingsLabel("Goals", icon: "target", color: .red)
            }

            NavigationLink {
                RecurringOperationListView()
            } label: {
                SettingsLabel("Recurring Operations", icon: "repeat", color: .purple)
            }

            NavigationLink {
                WalletShortcutSetupView(isPushed: true)
            } label: {
                SettingsLabel("Wallet Auto-Log", icon: "wallet.pass.fill", color: .black)
            }
        }
    }

    private var dataSection: some View {
        Section("Data") {
            if store.unlocksPro {
                NavigationLink {
                    ExportImportView(isPushed: true)
                } label: {
                    SettingsLabel("Export & Import", icon: "arrow.up.arrow.down", color: .teal)
                }
            } else {
                Button {
                    paywall = .importExport
                } label: {
                    HStack {
                        SettingsLabel("Export & Import", icon: "arrow.up.arrow.down", color: .teal)
                        Spacer(minLength: 0)
                        ProBadge()
                    }
                }
            }
        }
    }

    private var aboutSection: some View {
        Section {
            Button {
                openURL(ReviewInviteView.reviewURL)
            } label: {
                SettingsLabel("Rate ByJo", icon: "star.fill", color: .yellow)
            }
            Button {
                showWhatsNew = true
            } label: {
                SettingsLabel("What's New in ByJo", icon: "sparkles", color: .pink)
            }
            Button {
                openURL(Self.privacyURL)
            } label: {
                SettingsLabel("Privacy", icon: "hand.raised.fill", color: .blue)
            }
        } header: {
            Text("About")
        } footer: {
            Text(verbatim: "ByJo \(version)")
                .frame(maxWidth: .infinity)
                .padding(.top, 8)
        }
    }

    #if DEBUG
    private var debugSection: some View {
        Section {
            Button {
                MockDataGenerator.generate(in: modelContext)
                dismiss()
            } label: {
                Label(title: { Text(verbatim: "Insert Mock Data") }, icon: { Image(systemName: "wand.and.stars") })
            }
            Button(role: .destructive) {
                showResetConfirmation = true
            } label: {
                Label(title: { Text(verbatim: "Full Reset") }, icon: { Image(systemName: "trash") })
            }
            .confirmationDialog(Text(verbatim: "Erase everything?"), isPresented: $showResetConfirmation, titleVisibility: .visible) {
                Button(role: .destructive) {
                    let context = modelContext
                    dismiss()
                    Task { await DebugReset.run(in: context) }
                } label: {
                    Text(verbatim: "Erase and start over")
                }
            } message: {
                Text(verbatim: "Deletes all assets, operations, goals, categories and preferences, also from this build's iCloud, and starts onboarding again.")
            }
        } header: {
            Text(verbatim: "Debug")
        } footer: {
            Text(verbatim: "Only in debug builds. Test purchases stay: clear them in Xcode, Debug > StoreKit > Manage Transactions.")
        }
    }
    #endif
}

extension PaywallView.Context: Identifiable {
    var id: Self { self }
}

/// A Settings row's title with its icon on a colored tile, like the Settings app.
struct SettingsLabel: View {
    private let title: LocalizedStringKey
    private let icon: String
    private let color: Color

    init(_ title: LocalizedStringKey, icon: String, color: Color) {
        self.title = title
        self.icon = icon
        self.color = color
    }

    var body: some View {
        Label {
            Text(title)
                .foregroundStyle(Color.primary)
        } icon: {
            Image(systemName: icon)
                .font(.footnote.weight(.semibold))
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                .foregroundStyle(.white)
                .frame(width: 30, height: 30)
                .background(color.gradient, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
    }
}

/// Marks a row that needs ByJo Pro.
struct ProBadge: View {
    var body: some View {
        Text(verbatim: "Pro")
            .font(.caption.weight(.semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Color.accentColor, in: Capsule())
    }
}

#Preview {
    SettingsView()
        .environment(Store())
        .modelContainer(for: Asset.self, inMemory: true)
}
