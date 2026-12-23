//
//  OnboardingComponents.swift
//  ByJo
//

import SwiftUI
import UIKit

// MARK: - Keyboard Dismiss on Appear

private final class KeyboardDismissController: UIViewController {
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        view.window?.endEditing(true)
    }
}

struct KeyboardDismissOnAppear: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> UIViewController { KeyboardDismissController() }
    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {}
}

// MARK: - Animation Helper

extension View {
    func onboardingAppear(_ appeared: Bool, delay: Double = 0) -> some View {
        modifier(OnboardingAppear(appeared: appeared, delay: delay))
    }
}

/// Fades, unblurs and slides content up as a step appears. With Reduce Motion it only fades.
private struct OnboardingAppear: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let appeared: Bool
    let delay: Double

    func body(content: Content) -> some View {
        content
            .opacity(appeared ? 1 : 0)
            .blur(radius: appeared || reduceMotion ? 0 : 8)
            .offset(y: appeared || reduceMotion ? 0 : 20)
            .animation(
                reduceMotion
                    ? .easeInOut(duration: 0.25).delay(delay)
                    : .spring(response: 0.55, dampingFraction: 0.82).delay(delay),
                value: appeared
            )
    }
}
