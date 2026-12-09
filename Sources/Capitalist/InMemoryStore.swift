//
//  InMemoryStore.swift
//  Capitalist
//
//  A fake App Store for unit tests, so apps can exercise their purchase and
//  paywall logic without StoreKit, a test session, or a network.
//

import Foundation

/// A fake App Store for hermetic unit tests. Hand one to
/// ``Capitalist/init(store:)`` and the engine loads products, purchases,
/// restores and reconciles against it instead of StoreKit.
///
/// ```swift
/// let store = InMemoryStore(products: ["com.app.pro"])
/// let capitalist = Capitalist(store: store)
/// try await capitalist.register(productIDs: ["com.app.pro"])
/// try await capitalist.purchase("com.app.pro")   // .purchased
/// ```
///
/// There's no listener: ``grant(_:)`` and ``revoke(_:)`` change the store
/// silently, and the engine sees them on its next `refreshEntitlements()`,
/// `restore()` or `reload()` — so tests stay deterministic. The fake models
/// ownership only: no subscription statuses and no consumable ledger.
@MainActor public final class InMemoryStore {
	/// How purchases resolve.
	public enum PurchaseBehavior: Sendable, Equatable {
		case succeed
		case pending
		case cancel
		case fail(CapitalistError)
	}

	/// What the fake store sells. Registered ids outside this set don't load.
	public var products: Set<ProductID>
	/// Products the user owns.
	public private(set) var ownedProductIDs: Set<ProductID>
	/// How the next purchase resolves.
	public var purchaseBehavior: PurchaseBehavior = .succeed
	/// Simulate being offline: product fetches fail.
	public var failsProductFetch = false
	/// How many times the engine fetched products (`register` / `reload`).
	public internal(set) var productFetchCount = 0
	/// How many times the engine synced with the store (`restore()`).
	public internal(set) var syncCount = 0

	public init(products: Set<ProductID> = [], owned: Set<ProductID> = []) {
		self.products = products
		self.ownedProductIDs = owned
	}

	/// The user acquired `id` outside the engine (bought on another device,
	/// Ask to Buy approved).
	public func grant(_ id: ProductID) { ownedProductIDs.insert(id) }

	/// The user lost `id` (refund, removed from Family Sharing).
	public func revoke(_ id: ProductID) { ownedProductIDs.remove(id) }
}
