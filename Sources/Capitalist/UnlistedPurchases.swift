//
//  UnlistedPurchases.swift
//  Capitalist
//
//  StoreKit can hand over a verified transaction before it reports the
//  purchase itself. On macOS 27, `Transaction.currentEntitlements` and the
//  subscription status caught up about 0.2 s after `purchase` returned, so a
//  reconcile made straight away found nothing owned. These types let that
//  transaction stand in until StoreKit's own answer arrives.
//

import Foundation
import StoreKit

/// What a verified transaction says about owning its product, lifted out of
/// StoreKit's `Transaction` so the rule can be tested without a store.
struct VerifiedPurchase: Sendable, Equatable {
	let productID: ProductID
	var isConsumable = false
	var isUpgraded = false
	var revocationDate: Date?
	var expirationDate: Date?

	/// Whether StoreKit will report this purchase as owned once it catches up:
	/// not a consumable, not revoked, not replaced by an upgrade, not expired.
	func grantsOwnership(at date: Date) -> Bool {
		guard !isConsumable, !isUpgraded, revocationDate == nil else { return false }
		guard let expirationDate else { return true }
		return expirationDate > date
	}

	/// The status of a subscription until StoreKit reports its own. A new
	/// period renews unless the user turns that off, which only StoreKit knows.
	var subscribedStatus: SubscriptionStatus { .subscribed(expires: expirationDate ?? .distantFuture, willAutoRenew: true) }
}

extension VerifiedPurchase {
	init(_ transaction: Transaction) {
		productID = ProductID(transaction.productID)
		isConsumable = transaction.productType == .consumable
		isUpgraded = transaction.isUpgraded
		revocationDate = transaction.revocationDate
		expirationDate = transaction.expirationDate
	}
}

/// Purchases StoreKit has verified to this engine but doesn't report yet.
struct UnlistedPurchases: Sendable {
	/// How long a purchase may stand in. StoreKit catches up in a fraction of a
	/// second; past this, only its own answer counts.
	static let limit: TimeInterval = 60

	private var noted: [ProductID: (purchase: VerifiedPurchase, at: Date)] = [:]

	/// Remember a transaction StoreKit just verified. One that grants nothing
	/// (a refund, an upgrade, an ended period) withdraws what was remembered
	/// for its product instead.
	mutating func note(_ purchase: VerifiedPurchase, at date: Date = .now) {
		noted[purchase.productID] = purchase.grantsOwnership(at: date) ? (purchase, date) : nil
	}

	/// The purchases still standing in for StoreKit's answer. One StoreKit now
	/// reports itself (`reported`), one that has lapsed, and one noted longer
	/// ago than `limit` are forgotten: from then on StoreKit alone answers for
	/// that product, so a later refund or expiry takes it away.
	mutating func standingIn(beside reported: Set<ProductID>, at date: Date = .now) -> [VerifiedPurchase] {
		noted = noted.filter { id, entry in
			!reported.contains(id) && entry.purchase.grantsOwnership(at: date) && date.timeIntervalSince(entry.at) < Self.limit
		}
		return noted.values.map(\.purchase)
	}
}
