//
//  AppLockSettingsView.swift
//  ByJo
//

import SwiftUI

/// The App Lock switch, as a section of Settings.
struct AppLockSettingsSection: View {
    @Environment(\.scenePhase) private var scenePhase

    private let lock = AppLock.shared

    @State private var isAvailable = AppLock.isAvailable
    @State private var biometryName = AppLock.biometryName

    var body: some View {
        Section {
            Toggle(isOn: Binding(
                get: { lock.isEnabled },
                set: { enabled in Task { await lock.setEnabled(enabled) } }
            )) {
                SettingsLabel("App Lock", icon: "lock.fill", color: .gray)
            }
            .disabled(!isAvailable || lock.isAuthenticating)
            // The passcode may have been set in the Settings app meanwhile.
            .onChange(of: scenePhase) { _, phase in
                guard phase == .active else { return }
                isAvailable = AppLock.isAvailable
                biometryName = AppLock.biometryName
            }
        } header: {
            Text("Security")
        } footer: {
            VStack(alignment: .leading, spacing: 4) {
                if !isAvailable {
                    Text("Set a passcode in the Settings app to use App Lock.")
                } else if let biometryName {
                    Text("Asks for \(biometryName) or your device passcode each time you open ByJo.")
                } else {
                    Text("Asks for your device passcode each time you open ByJo.")
                }
                Text("Widgets keep showing your amounts on the Home Screen.")
            }
        }
    }
}
