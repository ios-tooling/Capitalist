//
//  Capitalist+Transactions.swift
//  Capitalist
//

import Foundation
import StoreKit

extension Capitalist {
	/// Process one incoming transaction: capture consumables (which vanish from
	/// `currentEntitlements` once finished), finish it, then reconcile state.
	/// The transaction itself counts in that reconcile: StoreKit can hand one
	/// over a moment before it reports the purchase.
	func ingest(_ verification: VerificationResult<Transaction>, finishing: Bool) async {
		guard let transaction = try? TransactionVerifier.verified(verification) else { return }

		if transaction.productType == .consumable, transaction.revocationDate == nil {
			consumables.record(productID: ProductID(transaction.productID),
							   date: transaction.purchaseDate,
							   transactionID: "\(transaction.id)")
		}
		if finishing { await transaction.finish() }
		unlistedPurchases.note(VerifiedPurchase(transaction))
		await refreshEntitlements()
	}

	/// Recompute ownership, subscription status, and entitlements from the
	/// single source of truth: the user's current StoreKit entitlements.
	///
	/// This is the reconcile-without-fetch: it never re-downloads product
	/// metadata, so it's cheap and works offline. When a subscription's status
	/// can't be read, its last known status is kept and access follows
	/// `Transaction.currentEntitlements`.
	///
	/// One thing is added to StoreKit's answer: a purchase it has just verified
	/// to this engine but doesn't report yet. See `UnlistedPurchases`.
	public func refreshEntitlements() async {
		if case .inMemory(let store) = backend {
			reconcile(with: store)
			return
		}

		let owned = await Self.scanCurrentEntitlements()
		var purchased = owned.nonSubscriptions
		var entitled = Set(purchased.flatMap { entitlements(for: $0) })
		var statuses: [ProductID: SubscriptionStatus] = [:]

		// Subscriptions are resolved authoritatively here (grace/retry aware).
		for (id, product) in products where product.isSubscription {
			let grantsAccess: Bool
			if let status = await subscriptionStatus(for: product) {
				statuses[id] = status
				grantsAccess = status.grantsAccess
			} else {
				statuses[id] = subscriptionStatuses[id]
				grantsAccess = owned.autoRenewables.contains(id)
			}
			if grantsAccess {
				purchased.insert(id)
				entitled.formUnion(entitlements(for: id))
			}
		}

		// Active subscriptions whose product isn't loaded (e.g. a cold, offline
		// launch) are trusted as StoreKit reports them.
		for id in owned.autoRenewables where products[id]?.isSubscription != true {
			purchased.insert(id)
			entitled.formUnion(entitlements(for: id))
		}

		// A purchase StoreKit just verified to this engine but doesn't report
		// yet still counts, until StoreKit catches up.
		for purchase in unlistedPurchases.standingIn(beside: purchased) {
			purchased.insert(purchase.productID)
			entitled.formUnion(entitlements(for: purchase.productID))
			if products[purchase.productID]?.isSubscription == true { statuses[purchase.productID] = purchase.subscribedStatus }
		}

		purchasedProductIDs = purchased
		subscriptionStatuses = statuses
		activeEntitlements = entitled
		cacheEntitlements()
	}
}
