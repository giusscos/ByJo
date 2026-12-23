//
//  ChartSelection.swift
//  ByJo
//
//  Tap a chart to select a value, or drag sideways to move through the data.
//  Vertical swipes still scroll the page.
//

import Charts
import SwiftUI
import UIKit

/// A drag that only starts sideways, so a chart inside a List doesn't block scrolling.
private struct SidewaysDrag: UIGestureRecognizerRepresentable {
    let onChange: (CGPoint) -> Void

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard let pan = gestureRecognizer as? UIPanGestureRecognizer else { return true }
            let velocity = pan.velocity(in: pan.view)
            return abs(velocity.x) > abs(velocity.y)
        }

        /// The list's scrolling and the swipe back wait until this drag turns out not to be sideways.
        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
            other is UIPanGestureRecognizer && !(other is UIScreenEdgePanGestureRecognizer)
        }
    }

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let recognizer = UIPanGestureRecognizer()
        recognizer.maximumNumberOfTouches = 1
        recognizer.delegate = context.coordinator
        return recognizer
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
        guard recognizer.state == .began || recognizer.state == .changed else { return }
        onChange(context.converter.localLocation)
    }
}

extension View {
    /// Selects the chart value under the finger. A tap on the selected value clears the selection.
    /// - Parameter value: The value at a point in the plot area, or nil when there is none.
    func chartSelection<Value: Hashable>(
        _ selection: Binding<Value?>,
        value: @escaping (ChartProxy, CGPoint) -> Value?
    ) -> some View {
        chartOverlay { proxy in
            GeometryReader { geometry in
                let plotOrigin = proxy.plotFrame.map { geometry[$0].origin } ?? .zero
                let find = { (location: CGPoint) in
                    value(proxy, CGPoint(x: location.x - plotOrigin.x, y: location.y - plotOrigin.y))
                }

                Rectangle()
                    .fill(.clear)
                    .contentShape(Rectangle())
                    .gesture(SpatialTapGesture().onEnded { tap in
                        let found = find(tap.location)
                        selection.wrappedValue = found == selection.wrappedValue ? nil : found
                    })
                    .gesture(SidewaysDrag { location in
                        if let found = find(location) { selection.wrappedValue = found }
                    })
            }
            // VoiceOver reads the chart's own marks.
            .accessibilityHidden(true)
        }
        .sensoryFeedback(.selection, trigger: selection.wrappedValue) { _, new in new != nil }
    }

    /// Selects a slice of a donut chart. `slices` are in drawing order.
    func donutSelection<ID: Hashable>(_ selection: Binding<ID?>, slices: [(id: ID, value: Double)]) -> some View {
        chartSelection(selection) { proxy, point in
            guard let angle = proxy.value(atAngle: proxy.angle(at: point), as: Double.self) else { return nil }
            var end = 0.0
            for slice in slices {
                end += slice.value
                if angle <= end { return slice.id }
            }
            return slices.last?.id
        }
    }
}
