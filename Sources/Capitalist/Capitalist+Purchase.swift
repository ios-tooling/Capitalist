//
//  Capitalist+Purchase.swift
//  Capitalist
//

import Foundation
import StoreKit
#if canImport(AppKit)
	import AppKit
#endif
#if canImport(UIKit)
	import UIKit
#endif

public extension Capitalist {
	/// Purchase a product. Pass `options` for promotional offers, app account
	/// tokens, quantity, etc.
	///
	/// On macOS, prefer ``purchase(_:confirmIn:options:)`` from UI code — a
	/// bare purchase has no window to host the confirmation sheet and can
	/// stall or come back `.cancelled` without ever showing UI.
	@discardableResult
	func purchase(_ id: ProductID, options: Set<StoreKit.Product.PurchaseOption> = []) async throws -> PurchaseOutcome {
		try await performPurchase(of: id) { try await $0.purchase(options: options) }
	}

	#if os(macOS)
		/// Purchase a product, hosting the confirmation sheet in `window`.
		/// Pass the user-facing window (for a sheet, its `sheetParent`).
		@available(macOS 15.2, *)
		@discardableResult
		func purchase(_ id: ProductID, confirmIn window: NSWindow, options: Set<StoreKit.Product.PurchaseOption> = []) async throws -> PurchaseOutcome {
			try await performPurchase(of: id) { try await $0.purchase(confirmIn: window, options: options) }
		}
	#endif

	#if canImport(UIKit) && !os(watchOS)
		/// Purchase a product, hosting the confirmation sheet in `scene`.
		@available(iOS 18.2, tvOS 18.2, visionOS 2.2, *)
		@discardableResult
		func purchase(_ id: ProductID, confirmIn scene: some UIScene, options: Set<StoreKit.Product.PurchaseOption> = []) async throws -> PurchaseOutcome {
			try await performPurchase(of: id) { try await $0.purchase(confirmIn: scene, options: options) }
		}
	#endif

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

extension Capitalist {
	/// Shared purchase core: resolves the product, tracks the phase, runs the
	/// platform-specific `buy` call, and ingests the outcome.
	func performPurchase(of id: ProductID, _ buy: (StoreKit.Product) async throws -> StoreKit.Product.PurchaseResult) async throws -> PurchaseOutcome {
		guard let storeProduct = products[id]?.storeProduct else {
			let error = CapitalistError.productNotFound(id)
			setError(error)
			throw error
		}

		setPhase(.purchasing(id))
		defer { setPhase(.idle) }

		do {
			let result = try await buy(storeProduct)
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
}
