//
//  ReadableContentWidth.swift
//  ByJo
//

import SwiftUI

/// Keeps a List's content at a comfortable width on wide screens (iPad, the iPhone Duo inner display),
/// centered, the way Settings does. The background still fills the screen. Compact width is unchanged.
private struct ReadableContentWidth: ViewModifier {
    let maxWidth: CGFloat
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var width: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            .contentMargins(.horizontal, sideMargin, for: .scrollContent)
    }

    /// nil keeps the system's own margins (the List's usual insets), which is what compact width
    /// and narrow columns need.
    private var sideMargin: CGFloat? {
        guard horizontalSizeClass == .regular, width > maxWidth else { return nil }
        return (width - maxWidth) / 2
    }
}

extension View {
    /// Centers scroll content at `maxWidth` points on regular width.
    func readableContentWidth(_ maxWidth: CGFloat = 720) -> some View {
        modifier(ReadableContentWidth(maxWidth: maxWidth))
    }

    /// A centered column for pages that aren't lists (onboarding, paywall, What's New), so cards,
    /// text and buttons don't stretch across an iPad. Use it on the content and on the bottom bar.
    func pageColumn(_ maxWidth: CGFloat = 520) -> some View {
        frame(maxWidth: maxWidth)
            .frame(maxWidth: .infinity)
    }

    /// On a ScrollView: a page shorter than a large screen sits in the middle instead of at the
    /// top. Compact width is unchanged.
    func centersShortPage() -> some View {
        modifier(CentersShortPage())
    }
}

private struct CentersShortPage: ViewModifier {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    func body(content: Content) -> some View {
        content
            .defaultScrollAnchor(horizontalSizeClass == .regular ? .center : .top, for: .alignment)
    }
}
