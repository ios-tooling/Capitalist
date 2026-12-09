//
//  Capitalist+ExternalPurchases.swift
//  Capitalist
//
//  Accepts purchases Capitalist didn't start — e.g. from SwiftUI's
//  `PurchaseAction` or `StoreView`'s `onInAppPurchaseCompletion` — whose
//  results are returned to the caller rather than delivered on
//  `Transaction.updates`.
//

import Foundation
import StoreKit

public extension Capitalist {
	/// Hand Capitalist the result of a purchase it didn't initiate. A verified
	/// transaction is finished, recorded (consumables) and reconciled, exactly
	/// as if ``purchase(_:options:)`` had made it.
	@discardableResult
	func handle(_ result: StoreKit.Product.PurchaseResult) async throws -> PurchaseOutcome {
		do {
			return try await settle(result)
		} catch {
			setError(error)
			throw error
		}
	}

	/// Hand Capitalist a purchase completion in the shape StoreKit's SwiftUI
	/// views deliver it:
	///
	/// ```swift
	/// StoreView(ids: ids)
	///     .onInAppPurchaseCompletion { _, result in
	///         try? await capitalist.handle(result)
	///     }
	/// ```
	@discardableResult
	func handle(_ result: Result<StoreKit.Product.PurchaseResult, any Error>) async throws -> PurchaseOutcome {
		switch result {
		case .success(let purchase):
			return try await handle(purchase)
		case .failure(let error as CapitalistError):
			setError(error)
			throw error
		case .failure(let error):
			let wrapped = CapitalistError.purchaseFailed("\(error)")
			setError(wrapped)
			CapitalistLog.error(error, "Purchase failed")
			throw wrapped
		}
	}
}

extension Capitalist {
	/// Maps a StoreKit purchase result to an outcome, ingesting (and finishing)
	/// a verified transaction. Shared by `performPurchase` and `handle`.
	func settle(_ result: StoreKit.Product.PurchaseResult) async throws(CapitalistError) -> PurchaseOutcome {
		switch result {
		case .success(let verification):
			guard let transaction = try? TransactionVerifier.verified(verification) else { throw .unverifiedTransaction }
			await ingest(.verified(transaction), finishing: true)
			let id = ProductID(transaction.productID)
			CapitalistLog.event("capitalist.purchased", id.rawValue)
			return .purchased(id)
		case .pending:
			return .pending
		case .userCancelled:
			return .cancelled
		@unknown default:
			return .cancelled
		}
	}
}
