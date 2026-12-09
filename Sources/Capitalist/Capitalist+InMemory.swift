//
//  Capitalist+InMemory.swift
//  Capitalist
//
//  The engine's in-memory counterparts of its StoreKit calls, used when it
//  was created with `init(store:)`.
//

import Foundation

extension Capitalist {
	/// Product fetch against the fake store. Products carry no `storeProduct`.
	func loadProducts(from store: InMemoryStore) throws {
		store.productFetchCount += 1
		if store.failsProductFetch { throw URLError(.notConnectedToInternet) }
		for id in registeredProductIDs where store.products.contains(id) {
			products[id] = CapitalistProduct(id: id, entitlements: entitlements(for: id), storeProduct: nil)
		}
	}

	/// Reconcile from the fake store's ownership and the entitlement mapping.
	/// No subscription statuses, no consumables, no cache write.
	func reconcile(with store: InMemoryStore) {
		purchasedProductIDs = store.ownedProductIDs
		subscriptionStatuses = [:]
		activeEntitlements = Set(store.ownedProductIDs.flatMap { entitlements(for: $0) })
	}

	/// Purchase against the fake store, with the same product lookup, phase
	/// tracking and error surfacing as the StoreKit path.
	func purchaseInMemory(_ id: ProductID, from store: InMemoryStore) async throws -> PurchaseOutcome {
		guard products[id] != nil else {
			let error = CapitalistError.productNotFound(id)
			setError(error)
			throw error
		}

		setPhase(.purchasing(id))
		defer { setPhase(.idle) }

		switch store.purchaseBehavior {
		case .succeed:
			store.grant(id)
			await refreshEntitlements()
			CapitalistLog.event("capitalist.purchased", id.rawValue)
			return .purchased(id)
		case .pending:
			return .pending
		case .cancel:
			return .cancelled
		case .fail(let error):
			setError(error)
			throw error
		}
	}
}
