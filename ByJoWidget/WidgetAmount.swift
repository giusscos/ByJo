//
//  WidgetAmount.swift
//  ByJoWidget
//

import Foundation

/// An amount written the way the app writes it: "-€173K", "¥38万". Short amounts follow
/// the language's own units, so never build them by hand from a symbol and a "K".
func widgetAmount(_ value: Double, currency: String, compact: Bool) -> String {
    let style = FloatingPointFormatStyle<Double>.Currency(code: currency)
    return value.formatted(compact ? style.notation(.compactName) : style.precision(.fractionLength(0)))
}
