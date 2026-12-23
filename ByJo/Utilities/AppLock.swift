//
//  AppLock.swift
//  ByJo
//

import LocalAuthentication
import OSLog
import SwiftUI

/// Optional lock with Face ID, Touch ID or the device passcode. Off by default, free for everyone.
/// ByJo locks when the whole app goes to the background and asks again when it comes back.
@MainActor
@Observable
final class AppLock {
    static let shared = AppLock()

    private static let enabledKey = "appLockEnabled"

    private(set) var isEnabled: Bool
    private(set) var isLocked: Bool
    private(set) var isAuthenticating = false

    /// True while the App Store's sheet is up. It makes the app inactive too, but the plans
    /// should stay visible behind it; really leaving the app still locks it.
    @ObservationIgnored var isPurchasing = false

    /// The system prompt appears on its own once per lock. After a cancel the user taps
    /// Unlock, otherwise dismissing the prompt would bring it straight back.
    @ObservationIgnored private var hasPrompted = false
    @ObservationIgnored private var context: LAContext?

    private static let logger = Logger(subsystem: "giusscos.ByJo", category: "AppLock")

    private init() {
        let enabled = UserDefaults.standard.bool(forKey: Self.enabledKey)
        isEnabled = enabled
        isLocked = enabled

        NotificationCenter.default.addObserver(
            forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main
        ) { _ in
            MainActor.assumeIsolated { AppLock.shared.lock() }
        }
    }

    /// Face ID, Touch ID or Optic ID when this device can use it, nil when only the passcode is available.
    static var biometryName: String? {
        let context = LAContext()
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil) else { return nil }
        switch context.biometryType {
        case .faceID: return String(localized: "Face ID")
        case .touchID: return String(localized: "Touch ID")
        case .opticID: return String(localized: "Optic ID")
        default: return nil
        }
    }

    /// False when the device has no passcode, so there is nothing to lock with.
    static var isAvailable: Bool {
        LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: nil)
    }

    func lock() {
        guard isEnabled else { return }
        isLocked = true
        hasPrompted = false
    }

    /// Asks as soon as the app is active, once per lock.
    func promptIfNeeded() async {
        guard isLocked, !hasPrompted else { return }
        hasPrompted = true
        await unlock()
    }

    func unlock() async {
        guard isLocked, !isAuthenticating else { return }

        // Removing the device passcode needs the passcode, so its owner did it. Without one
        // there is no way to unlock: open the app instead of keeping them out of their data.
        var error: NSError?
        if !LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: &error),
           error?.code == LAError.passcodeNotSet.rawValue {
            store(enabled: false)
            isLocked = false
            return
        }

        if await authenticate(reason: String(localized: "Unlock ByJo to see your finances.")) {
            isLocked = false
        }
    }

    #if DEBUG
    /// Full reset: turns the lock off without asking.
    func reset() {
        store(enabled: false)
        isLocked = false
    }
    #endif

    /// Turning the lock on or off asks for authentication first.
    func setEnabled(_ enabled: Bool) async {
        guard enabled != isEnabled, !isAuthenticating else { return }
        if await authenticate(reason: String(localized: "Confirm it's you to change App Lock.")) {
            store(enabled: enabled)
        }
    }

    private func store(enabled: Bool) {
        isEnabled = enabled
        UserDefaults.standard.set(enabled, forKey: Self.enabledKey)
    }

    private func authenticate(reason: String) async -> Bool {
        isAuthenticating = true
        defer { isAuthenticating = false }
        // Kept until the answer arrives: the system cancels the prompt when its context goes away.
        let context = LAContext()
        self.context = context
        defer { self.context = nil }
        do {
            return try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)
        } catch {
            Self.logger.info("Authentication failed: \(error.localizedDescription, privacy: .public) (\((error as NSError).code))")
            return false
        }
    }
}
