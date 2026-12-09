//
//  Capitalist+Entitlements.swift
//  Capitalist
//

import Foundation
import StoreKit

public extension Capitalist {
	/// Whether the user currently has access to a named entitlement.
	func hasAccess(to entitlement: Entitlement) -> Bool { activeEntitlements.contains(entitlement) }

	/// Whether the user owns a product (non-consumable, or an active subscription).
	func hasPurchased(_ id: ProductID) -> Bool { purchasedProductIDs.contains(id) }

	/// The subscription lifecycle state of a product.
	func status(of id: ProductID) -> SubscriptionStatus { subscriptionStatuses[id] ?? .notSubscribed }
}

extension Capitalist {
	/// The entitlements a product grants — its declared mapping, or (hybrid
	/// default) an entitlement equal to its own id when none was declared.
	func entitlements(for id: ProductID) -> [Entitlement] { Self.entitlements(for: id, mapping: registeredEntitlements) }

	/// The hybrid mapping, usable without an engine: `mapping[id]`, or an
	/// entitlement equal to the product's own id when none was declared.
	nonisolated static func entitlements(for id: ProductID, mapping: [ProductID: [Entitlement]]) -> [Entitlement] {
		let declared = mapping[id] ?? []
		return declared.isEmpty ? [Entitlement(id.rawValue)] : declared
	}

	/// The authoritative status for a subscription product, picking the status
	/// in the subscription group that belongs to this specific product. `nil`
	/// when StoreKit couldn't report a status (e.g. offline).
	func subscriptionStatus(for product: CapitalistProduct) async -> SubscriptionStatus? {
		guard let subscription = product.storeProduct?.subscription else { return .notSubscribed }
		guard let statuses = try? await subscription.status else { return nil }
		let match = statuses.first { status in
			TransactionVerifier.payload(status.transaction)?.productID == product.id.rawValue
		}
		return match?.capitalistStatus ?? .notSubscribed
	}
}

extension Product.SubscriptionInfo.Status {
	/// Maps StoreKit's renewal state to Capitalist's `SubscriptionStatus`.
	var capitalistStatus: SubscriptionStatus {
		let txn = TransactionVerifier.payload(transaction)
		let renewal = TransactionVerifier.payload(renewalInfo)
		let expiry = txn?.expirationDate
		switch state {
		case .subscribed: return .subscribed(expires: expiry ?? .distantFuture, willAutoRenew: renewal?.willAutoRenew ?? false)
		case .inGracePeriod: return .inGracePeriod(expires: renewal?.gracePeriodExpirationDate ?? expiry ?? .distantFuture)
		case .inBillingRetryPeriod: return .inBillingRetry
		case .expired: return .expired(at: expiry ?? .distantPast)
		case .revoked: return .revoked(at: txn?.revocationDate ?? expiry ?? .distantPast)
		default: return .notSubscribed
		}
	}
}
