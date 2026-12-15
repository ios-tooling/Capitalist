//
//  Capitalist.swift
//  Capitalist
//
//  A modern, on-device-only StoreKit 2 purchasing engine.
//

import Foundation
import Observation
import StoreKit

@MainActor @Observable
public final class Capitalist {
	/// Convenience shared instance for simple apps. Apps that want testability
	/// should construct their own and inject it via the environment.
	public static let shared = Capitalist()

	/// Loaded products, keyed by identifier.
	public internal(set) var products: [ProductID: CapitalistProduct] = [:]
	/// Non-consumables and active subscriptions the user owns.
	public internal(set) var purchasedProductIDs: Set<ProductID> = []
	/// Current subscription lifecycle state, per subscription product.
	public internal(set) var subscriptionStatuses: [ProductID: SubscriptionStatus] = [:]
	/// The set of entitlements the user currently has access to.
	public internal(set) var activeEntitlements: Set<Entitlement> = []
	/// Recorded consumable purchases.
	public internal(set) var consumables = ConsumableLedger()
	/// What the engine is currently doing.
	public internal(set) var phase: Phase = .idle
	/// The most recent error, for surfacing in UI.
	public internal(set) var lastError: CapitalistError?
	/// Whether `register`/`reload` has populated `products` at least once.
	public internal(set) var hasLoadedProducts = false

	/// Declared product → entitlement mapping (empty array ⇒ grant own id).
	var registeredEntitlements: [ProductID: [Entitlement]] = [:]
	var registeredProductIDs: Set<ProductID> = []
	/// Where products, ownership and purchases come from.
	let backend: Backend
	/// Purchases StoreKit verified to this engine but doesn't report yet.
	@ObservationIgnored var unlistedPurchases = UnlistedPurchases()
	private var updatesTask: Task<Void, Never>?

	enum Backend {
		case storeKit
		case inMemory(InMemoryStore)
	}

	public init() {
		backend = .storeKit
		loadCachedEntitlements()
		startTransactionListener()
	}

	/// A hermetic engine backed by a fake App Store, for unit tests. It starts
	/// no transaction listener and never reads or writes the entitlement cache,
	/// so it starts empty. See ``InMemoryStore``.
	public init(store: InMemoryStore) {
		backend = .inMemory(store)
	}

	/// Stop listening for transaction updates. The listener is otherwise
	/// process-lived; `weak self` ensures it never retains the engine.
	public func stop() { updatesTask?.cancel() }

	/// Long-lived listener for transactions that arrive after launch
	/// (renewals, Ask-to-Buy approvals, purchases made elsewhere).
	private func startTransactionListener() {
		updatesTask = Task { [weak self] in
			for await update in Transaction.updates {
				guard let self else { return }
				await self.ingest(update, finishing: true)
			}
		}
	}

	func setPhase(_ phase: Phase) { self.phase = phase }
	func setError(_ error: CapitalistError?) { self.lastError = error }
}
