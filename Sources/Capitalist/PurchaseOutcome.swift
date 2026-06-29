//
//  PurchaseOutcome.swift
//  Capitalist
//

import Foundation

/// The result of a purchase attempt, simplified from `Product.PurchaseResult`.
public enum PurchaseOutcome: Sendable, Equatable {
	case purchased(ProductID)
	/// Awaiting external approval (Ask to Buy / Strong Customer Authentication).
	/// The transaction will arrive later on the engine's update listener.
	case pending
	case cancelled
}
