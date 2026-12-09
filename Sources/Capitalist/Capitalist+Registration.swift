//
//  Capitalist+Registration.swift
//  Capitalist
//

import Foundation
import StoreKit

public extension Capitalist {
	/// Register products described type-safely (e.g. a `String` enum).
	func register(_ products: [any CapitalistProductDescribing]) async throws {
		var mapping: [ProductID: [Entitlement]] = [:]
		for product in products { mapping[product.productID] = product.entitlements }
		try await register(productIDs: products.map(\.productID), entitlements: mapping)
	}

	/// Register raw identifiers — supports runtime / server-driven products.
	/// `entitlements` is an optional per-product mapping; omit it to grant each
	/// product an entitlement equal to its own id.
	func register(productIDs ids: [ProductID], entitlements: [ProductID: [Entitlement]] = [:]) async throws {
		for (id, grants) in entitlements { registeredEntitlements[id] = grants }
		registeredProductIDs.formUnion(ids)
		try await reload()
	}

	/// Re-fetch StoreKit metadata for all registered products and reconcile
	/// entitlements from the user's current transactions. If the fetch fails
	/// (e.g. offline), entitlements are still reconciled before the error is
	/// thrown.
	func reload() async throws {
		setPhase(.loading)
		defer { setPhase(.idle) }
		do {
			if case .inMemory(let store) = backend {
				try loadProducts(from: store)
			} else {
				let loaded = try await StoreKit.Product.products(for: registeredProductIDs.map(\.rawValue))
				for storeProduct in loaded {
					let id = ProductID(storeProduct.id)
					products[id] = CapitalistProduct(id: id, entitlements: entitlements(for: id), storeProduct: storeProduct)
				}
			}
			hasLoadedProducts = true
			setError(nil)
		} catch {
			let wrapped = CapitalistError.purchaseFailed("\(error)")
			setError(wrapped)
			CapitalistLog.error(error, "Failed to load products")
			// Still reconcile, so an offline launch reflects what the user owns.
			await refreshEntitlements()
			throw wrapped
		}
		await refreshEntitlements()
	}
}
