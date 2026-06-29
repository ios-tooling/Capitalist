//
//  Capitalist+Transactions.swift
//  Capitalist
//

import Foundation
import StoreKit

extension Capitalist {
	/// Process one incoming transaction: capture consumables (which vanish from
	/// `currentEntitlements` once finished), finish it, then reconcile state.
	func ingest(_ verification: VerificationResult<Transaction>, finishing: Bool) async {
		guard let transaction = try? TransactionVerifier.verified(verification) else { return }

		if transaction.productType == .consumable, transaction.revocationDate == nil {
			consumables.record(productID: ProductID(transaction.productID),
							   date: transaction.purchaseDate,
							   transactionID: "\(transaction.id)")
		}
		if finishing { await transaction.finish() }
		await refreshEntitlements()
	}

	/// Recompute ownership, subscription status, and entitlements from the
	/// single source of truth: the user's current StoreKit entitlements.
	func refreshEntitlements() async {
		var purchased: Set<ProductID> = []
		var entitled: Set<Entitlement> = []

		for await result in Transaction.currentEntitlements {
			guard let transaction = try? TransactionVerifier.verified(result) else { continue }
			guard transaction.revocationDate == nil else { continue }
			// Subscriptions are resolved authoritatively below (grace/retry aware).
			guard transaction.productType != .autoRenewable else { continue }
			let id = ProductID(transaction.productID)
			purchased.insert(id)
			entitled.formUnion(entitlements(for: id))
		}

		var statuses: [ProductID: SubscriptionStatus] = [:]
		for (id, product) in products where product.isSubscription {
			let status = await subscriptionStatus(for: product)
			statuses[id] = status
			if status.grantsAccess {
				purchased.insert(id)
				entitled.formUnion(entitlements(for: id))
			}
		}

		purchasedProductIDs = purchased
		subscriptionStatuses = statuses
		activeEntitlements = entitled
		cacheEntitlements()
	}
}
