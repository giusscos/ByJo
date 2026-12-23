//
//  DebugReset.swift
//  ByJo
//

#if DEBUG
import SwiftData
import TipKit
import UserNotifications
import WidgetKit

/// Puts a debug build back to how it was right after installing: no data, no preferences,
/// onboarding first. Xcode's test purchases are kept; clear them in Xcode with
/// Debug > StoreKit > Manage Transactions.
@MainActor
enum DebugReset {
    private static let resetTipsKey = "debugResetTips"

    static func run(in context: ModelContext) async {
        AppLock.shared.reset()

        // Key by key: `@AppStorage` doesn't notice a whole domain going away.
        if let domain = Bundle.main.bundleIdentifier {
            UserDefaults.standard.persistentDomain(forName: domain)?.keys
                .forEach(UserDefaults.standard.removeObject)
        }
        // TipKit can only be reset before it is configured, at the next launch.
        UserDefaults.standard.set(true, forKey: resetTipsKey)

        // Onboarding replaces the tabs first, so no screen still shows a deleted record.
        try? await Task.sleep(for: .seconds(0.6))

        // One by one, not `delete(model:)`: that skips the cascade rules.
        (try? context.fetch(FetchDescriptor<Goal>()))?.forEach(context.delete)
        (try? context.fetch(FetchDescriptor<AssetOperation>()))?.forEach(context.delete)
        (try? context.fetch(FetchDescriptor<CategoryOperation>()))?.forEach(context.delete)
        (try? context.fetch(FetchDescriptor<Asset>()))?.forEach(context.delete)
        try? context.save()
        context.undoManager?.removeAllActions()

        if let defaults = UserDefaults.appGroup {
            defaults.dictionaryRepresentation().keys.forEach(defaults.removeObject)
        }
        let notifications = UNUserNotificationCenter.current()
        notifications.removeAllPendingNotificationRequests()
        notifications.removeAllDeliveredNotifications()
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// Call before `Tips.configure`.
    static func resetTipsIfNeeded() {
        guard UserDefaults.standard.bool(forKey: resetTipsKey) else { return }
        UserDefaults.standard.removeObject(forKey: resetTipsKey)
        try? Tips.resetDatastore()
    }
}
#endif
