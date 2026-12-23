//
//  AppLockCover.swift
//  ByJo
//

import SwiftUI

extension View {
    /// Hides the app while it is locked, and in the app switcher when App Lock is on.
    func appLocked() -> some View {
        modifier(AppLockModifier())
    }
}

private struct AppLockModifier: ViewModifier {
    @Environment(\.scenePhase) private var scenePhase

    private let lock = AppLock.shared

    func body(content: Content) -> some View {
        content
            .accessibilityHidden(lock.isLocked)
            // Covers the first frame, before the window below exists.
            .overlay {
                if lock.isLocked {
                    Color(.systemBackground)
                        .ignoresSafeArea()
                        .accessibilityHidden(true)
                }
            }
            // Sheets and full screen covers sit above any overlay, so the lock has its own window.
            .background(AppLockWindow(isLocked: lock.isLocked, isEnabled: lock.isEnabled))
            .onChange(of: scenePhase, initial: true) { _, phase in
                guard phase == .active else { return }
                Task { await lock.promptIfNeeded() }
            }
    }
}

/// Finds its scene and shows the lock screen in a window above everything else in it.
private struct AppLockWindow: UIViewRepresentable {
    let isLocked: Bool
    let isEnabled: Bool

    func makeUIView(context: Context) -> AnchorView { AnchorView() }

    func updateUIView(_ view: AnchorView, context: Context) {
        view.update(isLocked: isLocked, isEnabled: isEnabled)
    }

    static func dismantleUIView(_ view: AnchorView, coordinator: ()) {
        view.removeCover()
    }

    final class AnchorView: UIView {
        /// Built as soon as the lock is on and kept hidden: a window made while the app is
        /// already leaving the screen is too late for the app switcher's picture.
        private var cover: UIWindow?
        private weak var observedScene: UIWindowScene?

        private var isLocked = false
        private var isEnabled = false
        private var isInactive = false

        func update(isLocked: Bool, isEnabled: Bool) {
            self.isLocked = isLocked
            self.isEnabled = isEnabled
            refresh()
        }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            observeScene()
            refresh()
        }

        func removeCover() {
            cover?.isHidden = true
            cover = nil
            NotificationCenter.default.removeObserver(self)
            observedScene = nil
        }

        /// UIKit reports these while the app is still on screen. SwiftUI's `scenePhase`
        /// arrives an update later, after the first app switcher picture.
        private func observeScene() {
            guard let scene = window?.windowScene, scene !== observedScene else { return }
            NotificationCenter.default.removeObserver(self)
            observedScene = scene
            isInactive = scene.activationState != .foregroundActive
            NotificationCenter.default.addObserver(
                self, selector: #selector(sceneWillDeactivate), name: UIScene.willDeactivateNotification, object: scene)
            NotificationCenter.default.addObserver(
                self, selector: #selector(sceneDidActivate), name: UIScene.didActivateNotification, object: scene)
        }

        @objc private func sceneWillDeactivate() {
            // The Face ID prompt also deactivates the scene while App Lock is being changed.
            isInactive = !AppLock.shared.isAuthenticating && !AppLock.shared.isPurchasing
            refresh()
        }

        @objc private func sceneDidActivate() {
            isInactive = false
            refresh()
        }

        private func refresh() {
            guard isLocked || isEnabled else {
                cover?.isHidden = true
                cover = nil
                return
            }
            guard let scene = window?.windowScene else { return }

            let cover = cover ?? makeCover(in: scene)
            self.cover = cover

            let isCovered = isLocked || isInactive
            if isLocked, cover.isHidden {
                // The keyboard is drawn above other windows.
                scene.windows.forEach { $0.endEditing(true) }
            }
            if cover.isHidden == isCovered {
                cover.isHidden = !isCovered
            }
        }

        private func makeCover(in scene: UIWindowScene) -> UIWindow {
            let cover = UIWindow(windowScene: scene)
            cover.windowLevel = .alert + 1
            cover.tintColor = UIColor(named: "AccentColor")
            cover.rootViewController = UIHostingController(rootView: AppLockScreen())
            cover.accessibilityViewIsModal = true
            // Draws the screen once now, so it is ready the moment it is shown.
            cover.frame = scene.coordinateSpace.bounds
            cover.rootViewController?.view.frame = cover.bounds
            cover.rootViewController?.view.layoutIfNeeded()
            return cover
        }
    }
}

private struct AppLockScreen: View {
    private let lock = AppLock.shared

    var body: some View {
        ZStack {
            Color(.systemBackground)
                .ignoresSafeArea()

            // The icon stays in the middle, so it doesn't move when the app locks.
            Image(.appLogo)
                .resizable()
                .scaledToFit()
                .frame(width: 112, height: 112)
                .accessibilityHidden(true)
                .overlay(alignment: .top) {
                    // In the app switcher there is only the icon until the app is really locked.
                    if lock.isLocked {
                        unlockControls
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(width: 300)
                            .offset(y: 112 + 24)
                    }
                }
        }
    }

    private var unlockControls: some View {
        VStack(spacing: 20) {
            Text("ByJo is locked")
                .font(.title2.bold())
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)

            Button {
                Task { await lock.unlock() }
            } label: {
                Label("Unlock", systemImage: "lock.open.fill")
                    .font(.headline)
                    .padding(.horizontal, 12)
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
            .disabled(lock.isAuthenticating)
        }
    }
}
