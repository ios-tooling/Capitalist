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

	@Test("The static hybrid mapping matches the engine's")
	func staticMapping() {
		let mapping: [ProductID: [Entitlement]] = ["com.app.pro": ["premium"], "com.app.coins": []]
		#expect(Capitalist.entitlements(for: "com.app.pro", mapping: mapping) == ["premium"])
		#expect(Capitalist.entitlements(for: "com.app.coins", mapping: mapping) == ["com.app.coins"])
		#expect(Capitalist.entitlements(for: "com.app.unknown", mapping: [:]) == ["com.app.unknown"])
	}
}
