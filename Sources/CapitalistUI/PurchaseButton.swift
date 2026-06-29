//
//  PurchaseButton.swift
//  CapitalistUI
//
//  A cross-platform purchase button bound to a product. For richer
//  merchandising, apps can use Apple's native `StoreView` /
//  `SubscriptionStoreView` directly — the engine's transaction listener keeps
//  Capitalist's state in sync regardless of how the purchase is initiated.
//

import SwiftUI
import Capitalist

public struct PurchaseButton<Label: View>: View {
	private let id: ProductID
	private let capitalist: Capitalist
	@ViewBuilder private let label: () -> Label

	public init(_ id: ProductID, using capitalist: Capitalist = .shared, @ViewBuilder label: @escaping () -> Label) {
		self.id = id
		self.capitalist = capitalist
		self.label = label
	}

	public var body: some View {
		Button {
			Task { try? await capitalist.purchase(id) }
		} label: {
			label()
		}
		.disabled(capitalist.phase.isBusy || capitalist.hasPurchased(id))
	}
}
