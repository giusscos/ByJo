//
//  AssetType+Icon.swift
//  ByJo
//

import SwiftUI

extension AssetType {
    var icon: String {
        switch self {
        case .cash: "banknote.fill"
        case .bankAccount, .checkingAccount: "building.columns.fill"
        case .savingsAccount: "dollarsign.bank.building.fill"
        case .stocks, .etfs, .mutualFunds: "chart.line.uptrend.xyaxis"
        case .bonds: "doc.text.fill"
        case .crypto: "bitcoinsign"
        case .commodities, .preciousMetals: "cube.fill"
        case .privateEquity, .hedgeFund, .businessOwnership: "briefcase.fill"
        case .pensionFund, .pensionPlan, .ira, .rothIra, .annuity: "umbrella.fill"
        case .primaryResidence, .vacationHome: "house.fill"
        case .rentalProperty, .commercialProperty, .reit: "building.2.fill"
        case .land: "map.fill"
        case .vehicle, .autoLoan: "car.fill"
        case .art: "paintpalette.fill"
        case .collectibles: "star.fill"
        case .jewelry: "sparkles"
        case .lifeInsurance, .healthInsurance, .disabilityInsurance: "cross.case.fill"
        case .mortgage: "house.fill"
        case .creditCardDebt: "creditcard.fill"
        case .personalLoan: "person.fill"
        case .studentLoan: "graduationcap.fill"
        case .trustFund: "lock.shield.fill"
        case .intellectualProperty: "lightbulb.fill"
        case .peerToPeerLending, .crowdfundingInvestment: "person.2.fill"
        case .other: "square.grid.2x2.fill"
        }
    }

    /// One color per kind of asset; every debt is red, like its balance.
    var color: Color {
        if isDebt { return .red }
        switch self {
        case .cash, .bankAccount, .checkingAccount, .savingsAccount: return .blue
        case .stocks, .bonds, .mutualFunds, .etfs, .privateEquity, .hedgeFund,
             .peerToPeerLending, .crowdfundingInvestment: return .indigo
        case .crypto: return .orange
        case .primaryResidence, .rentalProperty, .vacationHome, .commercialProperty, .land, .reit: return .teal
        case .pensionFund, .pensionPlan, .ira, .rothIra, .annuity, .trustFund: return .purple
        case .commodities, .preciousMetals, .jewelry, .art, .collectibles, .vehicle: return .brown
        default: return .gray
        }
    }
}

/// The asset's kind as a white icon on its color.
struct AssetTypeIcon: View {
    let type: AssetType
    var size: CGFloat = 40

    var body: some View {
        Image(systemName: type.icon)
            .font(size > 36 ? .body.weight(.semibold) : .subheadline.weight(.semibold))
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(type.color.gradient, in: RoundedRectangle(cornerRadius: size * 0.28, style: .continuous))
            .accessibilityHidden(true)
    }
}
