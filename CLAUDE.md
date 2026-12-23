# ByJo — Claude Code Notes

## What the app is

ByJo is a personal finance tracker designed as a better alternative to spreadsheets. Users track net worth, manage budgets across multiple asset types, log recurring operations, set financial goals, and compare performance across time periods. All data stays on-device (privacy-first). Free plan up to 3 assets; ByJo Pro (subscription or lifetime, StoreKit 2) unlocks the rest.

## Core models (SwiftData)

| Model | Key fields | Notes |
|---|---|---|
| `Asset` | `name`, `type: AssetType`, `initialBalance: Decimal` | Has `operations: [AssetOperation]` and `goals: [Goal]` (cascade delete) |
| `AssetOperation` | `name`, `date`, `amount: Decimal`, `frequency: RecurrenceFrequency`, `swapId: UUID?` | Negative amount = expense. Linked to `Asset` + `CategoryOperation`. `swapId` links paired swap operations |
| `CategoryOperation` | `name` | Simple label for grouping operations |
| `Goal` | `title`, `startingAmount`, `targetAmount`, `dueDate?` | Linked to an `Asset`; optionally has a `CompletedGoal` |

`Asset.calculateCurrentBalance()` = `initialBalance + sum(operations.amount)`.

## Enums

- `AssetType` — 40+ types (cash, bank account, crypto, real estate, vehicles, loans, etc.)
- `CurrencyCode` — 50+ ISO codes with `symbol` computed property
- `RecurrenceFrequency` — `single | daily | weekly | monthly | yearly`; drives local notifications
- `OperationType` — `income | expense` (UI helper; sign of `amount` is the source of truth)
- `DateRangeOption` — `week | month | threeMonths | sixMonths | year | all`; used for filtering and comparisons

## App flow

```
ByJoApp → ContentView (.environment(store))
  ├─ !hasCompletedOnboarding → OnboardingView: Welcome → tour → first asset → plans
  │                              ("Start free trial", or "Continue for free")
  └─ TabView (Home / Assets / Operations / Search), free or Pro
```

There is no hard paywall. `Store.isPro = !purchasedSubscriptions.isEmpty || !purchasedProducts.isEmpty`.

## Free plan vs ByJo Pro (since 2026-11)

- **Free:** up to `Store.freeAssetLimit` (3) assets, unlimited operations and categories (with budgets), the basic Home cards, swaps, search, Siri/Shortcuts logging, the Wallet banner switch, App Lock.
- **Pro:** unlimited assets, goals, recurring operations, Home Screen widgets, export & import, the advanced Home charts (`HomeSection.isPro`: Net Worth History, Spending Trends, Savings Rate Trend, Expense Breakdown, Asset Allocation, Debt Payoff), and reordering/hiding Home sections in `CustomizeHomeView`.
- Locked Home charts stay visible, blurred, through `.proLockedCard(title:onUnlock:)`; tapping opens `PaywallView(context: .charts)`.
- Gate with `store.unlocksPro` (true while StoreKit loads, so subscribers never see a lock). Gates live where the feature opens: `EditAssetView` (new asset past the cap), `EditGoalView` (new goal), `ExportImportView`, and the frequency picker in `EditAssetOperationView`. The editors show `PaywallView(dismissOnUnlock: false)` in place of the form and switch to the form once Pro unlocks.
- Never remove or hide existing data on the free plan: existing goals, recurring operations and extra assets stay viewable and editable after a plan lapses.
- Widgets and App Intents can't ask StoreKit, so `Store` writes `ProAccess` (app group, `WidgetShared.swift`). Widgets wrap their view in `.proLocked()`; the Wallet intent won't create a 4th asset.

## Subscription / paywall

- `Store` is `@Observable`, created in `ContentView` as `@State var store = Store()` and injected with `.environment(store)`; views read it with `@Environment(Store.self)`.
- Paywall plans: `bjpro_3999_1y` (yearly, 7-day free trial, pre-selected), `byjo_399_1w` (weekly, no trial), `com.giusscos.byjoLifetime`. Older IDs in `productIds` / `productLifetimeIds` stay so their owners keep Pro.
- `PlanPickerView.swift` holds `PlanPicker`, `PlanPurchaseButton` (trial wording only for the yearly plan), `ProFeatureList` and `PaywallLegalFooter`, shared by `PaywallView` and `OnboardingPlansStep`. Adapted from yPrompt.
- Purchases return whether they unlocked Pro, and screens close through `PlanPurchaseButton(onPurchased:)` / `PaywallLegalFooter(onRestored:)`. Never rely only on `onChange(of: store.isPro)`: when Pro is already on (`-bypassPaywall`, an older plan) it never changes and the paywall stays open.
- Entitlements are kept as product IDs, not loaded products, so a subscriber keeps Pro offline.
- Debug launch arguments: `-bypassPaywall` turns Pro on, `-forceFree` shows the free plan whatever was test-purchased. `-seedStoreDemo` fills an empty store with the App Store screenshot data (`StoreDemoData`).
- Recurring reminders arrive when an operation is due, not before: don't promise otherwise.
- `PaywallView(context:)` is always closable; `context` sets the headline (upgrade, asset limit, goals, recurring, export & import).
- Purchases go through `store.purchase(product) { try await purchase($0) }` with `@Environment(\.purchase)`.

## Onboarding (redone 2026-11)

`OnboardingView` is shown on first launch via `@AppStorage("hasCompletedOnboarding")`:
1. **Welcome**: app icon, sample net worth card, "Your whole net worth. Private."
2. **Tour** (`OnboardingTourStep`): four swipeable pages (Wallet auto-log, recurring, charts, widgets), each with a looping scene.
3. **First asset**: type chips, balance and optional name (defaults to the type's name), all above the keyboard with a pinned Continue button. A debt type is typed as a plain amount and saved negative. Currency comes from the region and is changeable inline. No Skip button anywhere in onboarding; the step is left out when assets already exist (a reinstall whose data came back from iCloud).
4. **Plans** (`OnboardingPlansStep`): the user's net worth, plan cards, Pro features, "Continue for free".

A default `CategoryOperation("General")` is created when onboarding finishes. If Pro unlocks during onboarding (purchase, or a returning subscriber's entitlement loading), onboarding closes on its own. New installs skip the What's New sheet.

## Navigation

- No mixed "…" menus. Things set once live in `SettingsView` (gear on Home): Pro, currency, amount format, Customize Home, categories, goals, recurring, Wallet, App Lock, export & import, rate, privacy and the debug tools.
- What people do often is a `QuickActionsRow` under the main number (Home and asset detail). Each action appears once per screen: no "+" in the toolbar where the row has it, and lists show their toolbar "+" only once they have items (an empty list has its own button). Lists have one filter and sort menu (`FilterMenuLabel`) and show active filters in an `ActiveFiltersRow`.
- Empty lists use `EmptyStateView`. Screens opened both as a sheet and pushed use `EmbeddableNavigationStack(isPushed:)`; never nest a `NavigationStack` in a pushed view.
- `AssetFormFields` is the one form for adding or editing an asset, shared by onboarding and `EditAssetView`. Editors end with `.savesWhenClosed()`: SwiftData's autosave waits, and a force quit right after saving lost the entry.
- Tips show inside the page (`QuickActionsRow`), not with `popoverTip`, which touches the screen edges on iPhone. `BottomBarFade` must never take taps outside its bar.
- Notifications are asked for only when needed: setting an operation to recurring, or starting the trial. Never in onboarding.
- Animated previews live in `FeatureScenes.swift` and are shared by the tour and `PaywallView` (`illustration`). They use made-up data, play only while on screen, and show their finished picture with Reduce Motion. Only sample amounts move at random (`SampleWealth`), never the user's own; the plans step counts up to the real net worth once.
- Nothing stretches across an iPad or the open Duo: lists that can fill the screen use `.readableContentWidth()` (720 pt), and other pages (onboarding, paywall, What's New) use `.pageColumn()` on both the content and the bottom bar, plus `.centersShortPage()` on the ScrollView.
- Editors: Cancel on the left, Save on the right, Delete at the bottom with a confirmation. New operations open on the amount, set to outflow, with the last used account and category.
- Inflow is an up arrow, outflow a down arrow, everywhere. Asset types have an icon and color (`AssetType+Icon.swift`).
- Debug builds: Settings > Debug > Full Reset (`DebugReset`) erases everything and starts onboarding again; StoreKit test purchases stay.

## Key AppStorage keys

| Key | Type | Default | Purpose |
|---|---|---|---|
| `currencyCode` | `CurrencyCode` | `.usd` | Display currency throughout the app |
| `compactNumber` | `Bool` | `true` | Compact vs. full number formatting |
| `whatsNewVersion` | `String` | `""` | Last What's New release seen (`WhatsNewView.release`); onboarding sets it so new installs skip the sheet |
| `hasCompletedOnboarding` | `Bool` | `false` | Gate for onboarding vs. paywall on launch |

## Architecture notes

- **SwiftData** for all persistence; `ModelContainer` created in `ByJoApp` with `undoManager` attached
- **No Combine** — use `async/await` and SwiftUI reactive patterns
- `@Observable` (Observation framework) for `Store`, not `ObservableObject`
- `VersionedLabel` component wraps `Label` with an `#available(iOS 26, *)` check for the Liquid Glass era
- Swap operations: two `AssetOperation` records sharing the same `swapId` UUID represent a fund transfer between assets
- Recurring operations schedule local `UNUserNotificationCenter` notifications
- **App Lock** (`Utilities/AppLock.swift`, `Views/Security/`): optional Face ID / Touch ID / passcode lock, off by default, free. Locks on `didEnterBackground`; the cover is its own `UIWindow` because sheets sit above any overlay. The window is built as soon as the lock is on and raised from `UIScene.willDeactivate`, not `scenePhase`, which comes too late for the first app switcher picture. Keep a strong reference to the `LAContext` while it evaluates, or the prompt closes by itself. The Face ID text is in `Info.plist` and every `InfoPlist.strings`
- **Past balances import** (`Utilities/BalanceTable.swift`, Foundation only; `DataManager.importBalances`; `BalanceImportView`): a spreadsheet of balances over time becomes `initialBalance` + "Value update" operations, with `asset.timestamp` set to the first date. An existing asset only gets balances older than its own data, so its current balance never changes and importing twice adds nothing. Debts written as positive amounts are negated for `AssetType.isDebt`
- Income and spending figures only count `isCashFlow` operations. "Value update" operations (`isValueUpdate`, by category) change what an asset is worth, and swaps move money between assets: both count in balances, net worth and "This month", never in income or spending. New income/spending cards and widgets must filter with `isCashFlow`
- `DateRangeOption.dateRange` ends on the last second of the period, so compare with `<=`
- What's New ends with a card that opens `ReviewInviteView` (a note from Giuseppe and the App Store review link). It never opens by itself (guideline 5.6.1 bans custom review prompts), and it never shows invented reviews: quote only real App Store ones, word for word
- The review prompt is asked only after an operation is added, never over a sheet, What's New or the lock screen
- Charts are touchable: use `BalanceTrendView` (balances over time), `DonutChartView` (shares) or `.chartSelection(_:value:)` (`Views/Components/ChartSelection.swift`) on any new chart. Tap selects, tap again clears, sideways drag scrubs, vertical drag still scrolls the page; the card's header shows the selected value and date. Never use `chartXSelection` in a scrolling card
- `filterData(for:data:)` is a free function in `AssetOperation.swift` used across multiple views
- Parse typed amounts with `Decimal(string: text.normalizedAmountInput)` (`Utilities/AmountInput.swift`): the decimal pad types Eastern Arabic digits and `٫` in Arabic regions, which `Decimal(string:)` alone reads as nil
- App languages: `en`, `en-GB`, `de`, `es`, `fr`, `fr-CA`, `it`, `pt`, `pt-BR`, `ar`, `ja`, `nl`, `zh-Hans`, `zh-Hant` (Taiwan wording; iOS also uses it in Hong Kong). A new language needs `ByJo/<lang>.lproj` and `ByJoWidget/<lang>.lproj`, an entry in `CFBundleLocalizations` (`ByJo/Info.plist`) and in the project's `knownRegions`. `ar` is right-to-left; prefix labels that start with `≥` or `<` with U+200E so they aren't mirrored
- Read amounts from files with `BalanceAmountReader` and dates with `BalanceDateReader`: they settle the decimal separator and the day/month order once per file
- Color money going up or down with `Color.rise` / `Color.fall` / `Color.trend(up:)` (`ByJoWidget/TrendColor.swift`, shared with the app), never a hard-coded green/red: mainland China and Taiwan show rises in red and falls in green. That covers trend lines, month-over-month changes, adjustments, goal progress and inflow/outflow arrows and amounts. Debts, over-budget, expired goals, savings-rate thresholds, the spending gauge and destructive buttons keep plain green/red
- Widgets format money with `widgetAmount(_:currency:compact:)` (`ByJoWidget/WidgetAmount.swift`), which matches the app's `.compactName` style (`-€173K`, `¥38万`). Never build a short amount from a symbol and a "K"
- Accessibility helpers live in `Views/Components/AccessibilityHelpers.swift`: `.scaledFont(size:…, maxSize:)` for hero numbers (never a bare `.font(.system(size:))` in the app), `AdaptiveStack` (HStack that stacks at accessibility text sizes), `.motionAnimation(_:value:)` / `withMotionAnimation` (Reduce Motion), `Decimal.accessibilityCurrency(_:)` and `accessibilityChange(_:_:)` for VoiceOver amounts. Chart marks get `.accessibilityLabel`/`Value`; decorative duplicates (area under a line, legends) are hidden. Selected toggles carry `.isSelected` and a filled vs. outlined icon, not color alone
