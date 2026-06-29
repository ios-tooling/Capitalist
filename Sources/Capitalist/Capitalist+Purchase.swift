//
//  Capitalist+Purchase.swift
//  Capitalist
//

import Foundation
import StoreKit

public extension Capitalist {
	/// Purchase a product. Pass `options` for promotional offers, app account
	/// tokens, quantity, etc.
	@discardableResult
	func purchase(_ id: ProductID, options: Set<StoreKit.Product.PurchaseOption> = []) async throws -> PurchaseOutcome {
		guard let storeProduct = products[id]?.storeProduct else {
			let error = CapitalistError.productNotFound(id)
			setError(error)
			throw error
		}

		setPhase(.purchasing(id))
		defer { setPhase(.idle) }

		do {
			let result = try await storeProduct.purchase(options: options)
			switch result {
			case .success(let verification):
				let transaction = try TransactionVerifier.verified(verification)
				await ingest(.verified(transaction), finishing: true)
				CapitalistLog.event("capitalist.purchased", id.rawValue)
				return .purchased(id)
			case .pending:
				return .pending
			case .userCancelled:
				return .cancelled
			@unknown default:
				return .cancelled
			}
		} catch let error as CapitalistError {
			setError(error)
			throw error
		} catch {
			let wrapped = CapitalistError.purchaseFailed("\(error)")
			setError(wrapped)
			CapitalistLog.error(error, "Purchase failed for \(id)")
			throw wrapped
		}
	}

	/// Explicit user-initiated restore. Forces a sync with the App Store, then
	/// reconciles entitlements. Most apps rarely need this — `currentEntitlements`
	/// is reconciled automatically at launch.
	func restore() async throws {
		setPhase(.restoring)
		defer { setPhase(.idle) }
		do {
			try await AppStore.sync()
		} catch {
			CapitalistLog.error(error, "AppStore.sync failed")
		}
		await refreshEntitlements()
	}
}
