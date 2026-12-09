//
//  StoreIntegrationTests+ExternalPurchases.swift
//  CapitalistTests
//
//  Purchases made directly through StoreKit, bypassing Capitalist: handed to
//  the engine with `handle(_:)`, and seen by the static extension checks.
//

import Testing
import Foundation
import StoreKit
@testable import Capitalist

extension StoreIntegrationTests {
	@Test("handle(_:) ingests and finishes a purchase made directly through StoreKit")
	func handleExternalPurchase() async throws {
		let capitalist = try await makeCapitalist()
		let storeProduct = try #require(capitalist.products["nonconsumable.car"]?.storeProduct)
		let result = try await storeProduct.purchase()

		let outcome = try await capitalist.handle(result)
		#expect(outcome == .purchased("nonconsumable.car"))
		#expect(capitalist.hasPurchased("nonconsumable.car"))
		#expect(await !unfinishedProductIDs().contains("nonconsumable.car"))
	}

	@Test("Static checks see direct StoreKit purchases and never finish them")
	func staticChecks() async throws {
		let storeProducts = try await StoreKit.Product.products(for: ["nonconsumable.car", "subscription.pro"])
		for product in storeProducts { _ = try await product.purchase() }

		#expect(await Capitalist.hasPurchased("nonconsumable.car"))
		#expect(await Capitalist.purchasedProductIDs() == ["nonconsumable.car", "subscription.pro"])
		#expect(await Capitalist.hasAccess(to: "nonconsumable.car"))
		#expect(await Capitalist.hasAccess(to: "pro", entitlements: ["subscription.pro": ["pro"]]))
		#expect(await !Capitalist.hasAccess(to: "subscription.pro", entitlements: ["subscription.pro": ["pro"]]))
		#expect(await unfinishedProductIDs() == ["nonconsumable.car", "subscription.pro"])
	}

	private func unfinishedProductIDs() async -> Set<String> {
		var ids: Set<String> = []
		for await result in Transaction.unfinished {
			if case .verified(let transaction) = result { ids.insert(transaction.productID) }
		}
		return ids
	}
}
