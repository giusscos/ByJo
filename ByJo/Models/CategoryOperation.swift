//
//  CategoryOperation.swift
//  ByJo
//
//  Created by Giuseppe Cosenza on 08/11/24.
//

import Foundation
import SwiftUI
import SwiftData

@Model
final class CategoryOperation {
    var id: UUID = UUID()
    var name: String = ""
    var monthlyBudget: Decimal = 0

    @Relationship(deleteRule: .nullify, inverse: \AssetOperation.category) var assetOperations: [AssetOperation]?
    @Relationship(deleteRule: .nullify, inverse: \OperationSplit.category) var splits: [OperationSplit]?

    init(name: String) {
        self.name = name
    }
}

extension CategoryOperation {
    /// The category's name in every app language: it's saved in the language in use at the time.
    private static let valueUpdateNames: Set<String> = {
        let key = "Value update"
        let localized = Bundle.main.localizations.compactMap { language in
            Bundle.main.path(forResource: language, ofType: "lproj")
                .flatMap(Bundle.init(path:))?
                .localizedString(forKey: key, value: key, table: nil)
        }
        return Set(localized + [key])
    }()

    /// Holds the "Value update" operations written by Update value and by the past balances import.
    var isValueUpdate: Bool { Self.valueUpdateNames.contains(name) }
}
