//
//  Capitalist+ExtensionAccess.swift
//  Capitalist
//
//  Lightweight, UI-free ownership checks for app extensions and widgets,
//  read straight from `Transaction.currentEntitlements`.
//

import Foundation
import StoreKit

public extension Capitalist {
	/// The products the user currently owns, without an engine. Safe in app
	/// extensions and widgets: starts no listener, finishes no transactions,
	/// fetches no products, writes no cache, and works offline.
	///
	/// Subscriptions are trusted as `Transaction.currentEntitlements` reports
	/// them (active or in grace period) — there's no billing-retry detail here.
	nonisolated static func purchasedProductIDs() async -> Set<ProductID> { await scanCurrentEntitlements().all }

	/// Whether the user owns `id`. See ``purchasedProductIDs()``.
	nonisolated static func hasPurchased(_ id: ProductID) async -> Bool { await purchasedProductIDs().contains(id) }

	/// Whether any owned product grants `entitlement` under `mapping`. Products
	/// with no declared mapping grant an entitlement equal to their own id
	/// (the hybrid default). See ``purchasedProductIDs()``.
	nonisolated static func hasAccess(to entitlement: Entitlement, entitlements mapping: [ProductID: [Entitlement]] = [:]) async -> Bool {
		await purchasedProductIDs().contains { entitlements(for: $0, mapping: mapping).contains(entitlement) }
	}
}

extension Capitalist {
	/// Verified, unrevoked products from `Transaction.currentEntitlements`.
	struct OwnedProductIDs: Sendable {
		var nonSubscriptions: Set<ProductID> = []
		/// Auto-renewables StoreKit currently lists, i.e. active or in grace period.
		var autoRenewables: Set<ProductID> = []

		var all: Set<ProductID> { nonSubscriptions.union(autoRenewables) }
	}

	/// The one scan of `Transaction.currentEntitlements`, shared by the static
	/// checks and `refreshEntitlements()`. Read-only: finishes nothing.
	nonisolated static func scanCurrentEntitlements() async -> OwnedProductIDs {
		var owned = OwnedProductIDs()
		for await result in Transaction.currentEntitlements {
			guard let transaction = try? TransactionVerifier.verified(result) else { continue }
			guard transaction.revocationDate == nil else { continue }
			let id = ProductID(transaction.productID)
			if transaction.productType == .autoRenewable {
				owned.autoRenewables.insert(id)
			} else {
				owned.nonSubscriptions.insert(id)
			}
		}
		return owned
	}
}
