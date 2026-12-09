//
//  EntitlementCacheTests.swift
//  CapitalistTests
//
//  `SharedSettings` is process-global. Every test here that redirects it does
//  so synchronously on the main actor, so no other engine (all main-actor) can
//  interleave a cache write; the suite is serialized as well.
//

import Testing
import Foundation
import SharedSettings
@testable import Capitalist

@Suite("Entitlement cache", .serialized) @MainActor
struct EntitlementCacheTests {
	@Test("cachedEntitlements reads what a live engine cached")
	func cachedEntitlementsReadsLiveCache() {
		let suiteName = "capitalist.tests.\(UUID().uuidString)"
		let defaults = UserDefaults(suiteName: suiteName)!
		SharedSettings.instance.set(userDefaults: defaults)
		defer {
			SharedSettings.instance.set(userDefaults: .standard)
			defaults.removePersistentDomain(forName: suiteName)
		}

		#expect(Capitalist.cachedEntitlements.isEmpty)
		let capitalist = Capitalist()
		defer { capitalist.stop() }
		capitalist.activeEntitlements = ["premium", "ad_free"]
		capitalist.cacheEntitlements()
		#expect(Capitalist.cachedEntitlements == ["premium", "ad_free"])
		#expect(defaults.stringArray(forKey: "capitalist.activeEntitlements") == ["ad_free", "premium"])
	}

	@Test("An in-memory engine never writes the cache")
	func inMemoryIsHermetic() async throws {
		// A unique entitlement can only reach the cache if this engine wrote it,
		// so the check holds whichever store SharedSettings currently points at.
		let marker = Entitlement("hermetic.\(UUID().uuidString)")
		let store = InMemoryStore(products: ["com.app.pro"])
		let capitalist = Capitalist(store: store)
		try await capitalist.register(productIDs: ["com.app.pro"], entitlements: ["com.app.pro": [marker]])
		try await capitalist.purchase("com.app.pro")
		try await capitalist.restore()
		#expect(capitalist.hasAccess(to: marker))
		#expect(!Capitalist.cachedEntitlements.contains(marker))
	}

	@Test("The static hybrid mapping matches the engine's")
	func staticMapping() {
		let mapping: [ProductID: [Entitlement]] = ["com.app.pro": ["premium"], "com.app.coins": []]
		#expect(Capitalist.entitlements(for: "com.app.pro", mapping: mapping) == ["premium"])
		#expect(Capitalist.entitlements(for: "com.app.coins", mapping: mapping) == ["com.app.coins"])
		#expect(Capitalist.entitlements(for: "com.app.unknown", mapping: [:]) == ["com.app.unknown"])
	}
}
