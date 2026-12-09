//
//  StoreIntegrationTests.swift
//  CapitalistTests
//
//  Drives the real engine against a StoreKit test session. Runs only hosted in
//  an app: the Test Harness project's CapitalistTestAppTests target compiles
//  these files by reference. Skipped by `swift test` and unhosted `xcodebuild`.
//

import Testing
import Foundation
import StoreKit
import StoreKitTest
import Capitalist

/// `SKTestSession` loads no products unless the tests are hosted in an app:
/// not in SwiftPM's `swiftpm-testing-helper`, nor in Xcode's unhosted `xctest`
/// agent. Run only when the main bundle is an `.app`; skip everywhere else.
/// Skipped on macOS too: there `AppStore.sync()` reaches the real sandbox and
/// wants an Apple ID, so the suite doesn't pass there yet.
let storeKitTestingAvailable: Bool = {
	#if os(macOS)
		false
	#else
		Bundle.main.bundleURL.pathExtension == "app"
	#endif
}()

@MainActor
@Suite("StoreKit integration", .serialized, .enabled(if: storeKitTestingAvailable))
final class StoreIntegrationTests {
	let session: SKTestSession

	init() async throws {
		#if SWIFT_PACKAGE
			let bundle = Bundle.module
		#else
			let bundle = Bundle(for: StoreIntegrationTests.self)
		#endif
		let url = bundle.url(forResource: "Products", withExtension: "storekit")!
		session = try SKTestSession(contentsOf: url)
		session.disableDialogs = true
		try #require(await resetStore(), "The StoreKit test session did not clear")
	}

	func makeCapitalist() async throws -> Capitalist {
		let capitalist = Capitalist()
		try await capitalist.register(
			productIDs: ["nonconsumable.car", "consumable.fuel.octane87", "subscription.pro"],
			entitlements: ["subscription.pro": ["pro"]]
		)
		return capitalist
	}

	@Test("Loads registered products, including runtime-supplied ids")
	func loadsProducts() async throws {
		let capitalist = try await makeCapitalist()
		#expect(capitalist.hasLoadedProducts)
		#expect(capitalist.products["nonconsumable.car"]?.isLoaded == true)
		#expect(capitalist.products["subscription.pro"]?.isSubscription == true)
	}

	@Test("Buying a non-consumable grants ownership and its own-id entitlement")
	func purchaseNonConsumable() async throws {
		let capitalist = try await makeCapitalist()
		let outcome = try await capitalist.purchase("nonconsumable.car")
		#expect(outcome == .purchased("nonconsumable.car"))
		#expect(capitalist.hasPurchased("nonconsumable.car"))
		// Hybrid default: a product with no declared entitlement grants its own id.
		#expect(capitalist.hasAccess(to: "nonconsumable.car"))
	}

	@Test("Buying a subscription grants its declared entitlement and an active status")
	func purchaseSubscription() async throws {
		let capitalist = try await makeCapitalist()
		_ = try await capitalist.purchase("subscription.pro")
		#expect(capitalist.hasAccess(to: "pro"))
		#expect(capitalist.status(of: "subscription.pro").grantsAccess)
	}

	@Test("Consumables accumulate in the ledger and are not treated as ownership")
	func purchaseConsumable() async throws {
		let capitalist = try await makeCapitalist()
		_ = try await capitalist.purchase("consumable.fuel.octane87")
		// StoreKit hands an unfinished transaction back for a repeat purchase, so
		// wait until storekitd registers that Capitalist finished the first.
		try #require(await eventually { await !unfinishedProductIDs().contains("consumable.fuel.octane87") })
		_ = try await capitalist.purchase("consumable.fuel.octane87")
		#expect(capitalist.consumables.count(of: "consumable.fuel.octane87") == 2)
		#expect(!capitalist.hasPurchased("consumable.fuel.octane87"))
	}

	@Test("Expiring a subscription drops access — the renewal lifecycle is honored")
	func expireSubscription() async throws {
		let capitalist = try await makeCapitalist()
		_ = try await capitalist.purchase("subscription.pro")
		#expect(capitalist.hasAccess(to: "pro"))

		try session.expireSubscription(productIdentifier: "subscription.pro")
		try #require(await eventually { await !ownedProductIDs().contains("subscription.pro") })
		await capitalist.refreshEntitlements()

		#expect(!capitalist.status(of: "subscription.pro").grantsAccess)
		#expect(!capitalist.hasAccess(to: "pro"))
	}
}
