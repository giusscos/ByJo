//
//  QuickActionsRow.swift
//  ByJo
//

import SwiftUI
import TipKit

struct QuickAction: Identifiable {
    let id: String
    let title: LocalizedStringKey
    /// Full name for VoiceOver, where the short title alone says too little.
    let accessibilityTitle: LocalizedStringKey
    let icon: String
    var isProminent = false
    var isEnabled = true
    var tip: (any Tip)?
    let action: () -> Void
}

/// The things people do most on a screen, one tap away under its main number.
struct QuickActionsRow: View {
    let actions: [QuickAction]

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var rowWidth: CGFloat = 0

    var body: some View {
        // Two columns at accessibility text sizes, so labels keep their words whole.
        let columns = Array(
            repeating: GridItem(.flexible(), spacing: 8, alignment: .top),
            count: dynamicTypeSize.isAccessibilitySize ? 2 : actions.count
        )
        VStack(spacing: 0) {
            grid(columns: columns)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { rowWidth = $0 }

            // In the page rather than a popover, which on iPhone always touches the screen's
            // edge: it lines up with the cards and covers nothing.
            if let index = actions.firstIndex(where: { $0.tip != nil }) {
                TipView(actions[index].tip)
                    .tipViewStyle(QuickActionTipStyle(arrowCenter: arrowCenter(for: index)))
                    .tipBackground(Color.clear)
            }
        }
    }

    /// Where the middle of an action is, or nil at large text sizes, where they take two rows.
    private func arrowCenter(for index: Int) -> CGFloat? {
        guard rowWidth > 0, !dynamicTypeSize.isAccessibilitySize else { return nil }
        let columnWidth = (rowWidth - 8 * CGFloat(actions.count - 1)) / CGFloat(actions.count)
        return (columnWidth + 8) * CGFloat(index) + columnWidth / 2
    }

    private func grid(columns: [GridItem]) -> some View {
        LazyVGrid(columns: columns, spacing: 16) {
            ForEach(actions) { item in
                Button(action: item.action) {
                    VStack(spacing: 8) {
                        Image(systemName: item.icon)
                            .font(.title3.weight(.semibold))
                            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                            .foregroundStyle(item.isProminent ? Color.white : Color.accentColor)
                            .frame(width: 56, height: 56)
                            .background(
                                item.isProminent ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(Color.accentColor.opacity(0.14)),
                                in: Circle()
                            )
                        Text(item.title)
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(Color.primary)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                            .minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(QuickActionButtonStyle())
                .disabled(!item.isEnabled)
                .accessibilityLabel(Text(item.accessibilityTitle))
            }
        }
    }
}

/// Its own style, so each button in a list row takes only its own taps.
private struct QuickActionButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(isEnabled ? (configuration.isPressed ? 0.6 : 1) : 0.35)
    }
}

/// The standard tip on a card of its own, with an arrow up to the action it's about.
private struct QuickActionTipStyle: TipViewStyle {
    let arrowCenter: CGFloat?

    private let arrowSize = CGSize(width: 22, height: 10)

    func makeBody(configuration: Configuration) -> some View {
        MiniTipViewStyle.miniTip
            .makeBody(configuration: configuration)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20))
            .overlay(alignment: .topLeading) {
                if let arrowCenter {
                    TipArrow()
                        .fill(Color(.secondarySystemGroupedBackground))
                        .frame(width: arrowSize.width, height: arrowSize.height)
                        // Padding, not an x offset, which wouldn't follow right-to-left languages.
                        .padding(.leading, arrowCenter - arrowSize.width / 2)
                        .offset(y: -arrowSize.height)
                }
            }
            .padding(.top, arrowSize.height + 6)
    }
}

private struct TipArrow: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.midX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.closeSubpath()
        }
    }
}
