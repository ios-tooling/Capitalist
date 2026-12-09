//
//  EntitlementCache.swift
//  Capitalist
//
//  Persists the active entitlement set via SharedSettings so a cold, offline
//  launch reflects access instantly, before StoreKit is consulted.
//

import Foundation
import SharedSettings

struct CapitalistEntitlementsKey: SettingsKey {
	typealias Payload = [String]
	static var defaultValue: [String] { [] }
	static var name: String { "capitalist.activeEntitlements" }
	static var location: SettingsLocation { .userDefaults }
}

public extension Capitalist {
	/// The entitlement set the last live engine reconciled, available
	/// synchronously with no StoreKit — e.g. for a widget's first render.
	///
	/// It lives in SharedSettings' UserDefaults store (`.standard` by default).
	/// To share it with an app extension, both processes call
	/// `SharedSettings.instance.set(userDefaults: UserDefaults(suiteName: "group.…")!)`
	/// before creating any `Capitalist` (including first touching
	/// `Capitalist.shared`), since `init` reads the cache.
	nonisolated static var cachedEntitlements: Set<Entitlement> {
		Set(SharedSettings[CapitalistEntitlementsKey.self].map { Entitlement($0) })
	}
}

extension Capitalist {
	func loadCachedEntitlements() {
		activeEntitlements = Self.cachedEntitlements
	}

	func cacheEntitlements() {
		SharedSettings[CapitalistEntitlementsKey.self] = activeEntitlements.map(\.id).sorted()
	}
}
