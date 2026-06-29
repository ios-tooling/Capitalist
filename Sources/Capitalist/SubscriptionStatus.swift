//
//  SubscriptionStatus.swift
//  Capitalist
//

import Foundation

/// The lifecycle state of an auto-renewable subscription, derived entirely
/// from StoreKit 2 (`Product.SubscriptionInfo.Status`) — one source of truth.
public enum SubscriptionStatus: Sendable, Equatable {
	case notSubscribed
	case subscribed(expires: Date, willAutoRenew: Bool)
	/// Billing failed but the user retains access for a grace window.
	case inGracePeriod(expires: Date)
	/// Grace period elapsed; Apple is retrying billing. Access should be denied.
	case inBillingRetry
	case expired(at: Date)
	/// Refunded or removed from Family Sharing.
	case revoked(at: Date)

	/// Whether the subscription currently entitles the user to paid features.
	public var grantsAccess: Bool {
		switch self {
		case .subscribed, .inGracePeriod: true
		case .notSubscribed, .inBillingRetry, .expired, .revoked: false
		}
	}

	public var expirationDate: Date? {
		switch self {
		case .subscribed(let date, _), .inGracePeriod(let date), .expired(let date), .revoked(let date): date
		case .notSubscribed, .inBillingRetry: nil
		}
	}
}
