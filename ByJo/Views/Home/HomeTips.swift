//
//  HomeTips.swift
//  ByJo
//

import TipKit

struct AddOperationTip: Tip {
    @Parameter
    static var isReady: Bool = false

    var rules: [Rule] {
        [#Rule(Self.$isReady) { $0 }]
    }

    var title: Text {
        Text("Log your first transaction")
    }

    var message: Text? {
        Text("Tap + to record inflows or outflows and keep your balances up to date.")
    }

    var image: Image? {
        Image(systemName: "arrow.up.arrow.down.circle.fill")
    }
}
