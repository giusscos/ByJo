//
//  EmbeddableNavigationStack.swift
//  ByJo
//

import SwiftUI

/// A screen that opens either as its own sheet or pushed from another screen: it brings a
/// navigation stack only when nothing around it has one.
struct EmbeddableNavigationStack<Content: View>: View {
    /// True when the screen is pushed.
    let isPushed: Bool
    @ViewBuilder let content: Content

    var body: some View {
        if isPushed {
            content
        } else {
            NavigationStack { content }
        }
    }
}
