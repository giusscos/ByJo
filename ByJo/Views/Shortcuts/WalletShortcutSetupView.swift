//
//  WalletShortcutSetupView.swift
//  ByJo
//

import SwiftUI

struct WalletShortcutSetupView: View {
    var isPushed = false

    private static let shortcutURL = URL(string: "https://www.icloud.com/shortcuts/c29808a91f934297a0470ed96cfcfa8b")!
    private static let createAutomationURL = URL(string: "shortcuts://create-automation")!

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    @AppStorage("showApplePayShortcutBanner") private var showWalletShortcutBanner: Bool = true

    var body: some View {
        EmbeddableNavigationStack(isPushed: isPushed) {
            List {
                introSection
                getShortcutSection
                createAutomationSection
                stepsSection
                tipSection
                completedSection
            }
            .navigationTitle("Wallet Auto-Log")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if !isPushed {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Done") { dismiss() }
                    }
                }
            }
        }
    }

    // MARK: - Sections

    private var introSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                Label("Auto-log card taps", systemImage: "wallet.pass.fill")
                    .font(.headline)

                Text("Add the shared ByJo Wallet Auto-Log shortcut, then wire a Transaction automation so each NFC tap logs into ByJo. Assets and categories are matched or created from the names you pass.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 4)
        }
    }

    private var getShortcutSection: some View {
        Section {
            Button {
                openURL(Self.shortcutURL)
            } label: {
                Label("Get Shortcut", systemImage: "square.and.arrow.down")
            }
        } footer: {
            Text("Opens the shared ByJo Wallet Auto-Log shortcut so you can add it to Shortcuts.")
        }
    }

    private var createAutomationSection: some View {
        Section {
            Button {
                openURL(Self.createAutomationURL)
            } label: {
                Label("Create Automation", systemImage: "arrow.up.forward.app")
            }
        } footer: {
            Text("Opens Shortcuts to create a new Transaction / Wallet automation.")
        }
    }

    private var stepsSection: some View {
        Section("Setup steps") {
            setupStep(number: 1, text: "Tap Get Shortcut and add ByJo Wallet Auto-Log.")
            setupStep(number: 2, text: "Tap Create Automation and choose Transaction (or Wallet on newer iOS).")
            setupStep(number: 3, text: "Select the cards to track, then choose Run Immediately.")
            setupStep(number: 4, text: "Add Action → Run Shortcut → ByJo Wallet Auto-Log (or open the shortcut and confirm Merchant, Amount, and Asset Name mappings).")
            setupStep(number: 5, text: "Optionally set Category Name. Leave empty to categorize later in ByJo.")
        }
    }

    private var tipSection: some View {
        Section {
            Label(
                "If taps never log, enable Mobile Data for Wallet in Settings → Apps → Wallet.",
                systemImage: "info.circle"
            )
            .font(.subheadline)
            .foregroundStyle(.secondary)
        }
    }

    private var completedSection: some View {
        Section {
            Button {
                showWalletShortcutBanner = false
                dismiss()
            } label: {
                Label("I've set this up", systemImage: "checkmark.circle.fill")
            }
        } footer: {
            Text("This hides the tip on Home. You can always show it again from Customize Home.")
        }
    }

    private func setupStep(number: Int, text: LocalizedStringKey) -> some View {
        Label {
            Text(text)
        } icon: {
            Text("\(number)")
                .font(.caption.weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 22, height: 22)
                .background(Circle().fill(.tint))
        }
        .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
    }
}

#Preview {
    WalletShortcutSetupView()
}
