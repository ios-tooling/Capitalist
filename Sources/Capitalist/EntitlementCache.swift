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

extension Capitalist {
	func loadCachedEntitlements() {
		let ids = SharedSettings[CapitalistEntitlementsKey.self]
		activeEntitlements = Set(ids.map { Entitlement($0) })
	}

	func cacheEntitlements() {
		SharedSettings[CapitalistEntitlementsKey.self] = activeEntitlements.map(\.id).sorted()
	}
}
