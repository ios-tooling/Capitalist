//
//  Capitalist+PurchaseAction.swift
//  CapitalistUI
//

import SwiftUI
import StoreKit
import Capitalist

public extension Capitalist {
	/// Purchase a product through SwiftUI's purchase action:
	///
	/// ```swift
	/// @Environment(\.purchase) private var purchase
	/// try await capitalist.purchase("com.app.pro", using: purchase)
	/// ```
	///
	/// SwiftUI's purchase action hosts the confirmation UI in the view's own
	/// scene/window on every platform, so this is the recommended way to buy
	/// from SwiftUI — no `UIScene` or `NSWindow` needed, and no macOS stall.
	@discardableResult
	func purchase(_ id: ProductID, using action: PurchaseAction, options: Set<StoreKit.Product.PurchaseOption> = []) async throws -> PurchaseOutcome {
		try await performPurchase(of: id) { try await action($0, options: options) }
	}
}
