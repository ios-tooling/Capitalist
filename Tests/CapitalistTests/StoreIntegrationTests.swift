//
//  StoreIntegrationTests.swift
//  CapitalistTests
//
//  Drives the real engine against a StoreKit test session. Runs in Xcode and,
//  where supported, under `swift test`.
//

import Testing
import Foundation
import StoreKit
import StoreKitTest
@testable import Capitalist

/// `SKTestSession`'s backing store is unavailable inside SwiftPM's CLI test
/// helper, but works in an Xcode test host. Auto-skip in the former so
/// `swift test` stays green; these run for real under Xcode / `xcodebuild test`.
let storeKitTestingAvailable: Bool = {
	!(Bundle.main.executablePath ?? "").contains("swiftpm-testing-helper")
}()

@MainActor
@Suite("StoreKit integration", .serialized, .enabled(if: storeKitTestingAvailable))
final class StoreIntegrationTests {
	let session: SKTestSession

	init() throws {
		let url = Bundle.module.url(forResource: "Products", withExtension: "storekit")!
		session = try SKTestSession(contentsOf: url)
		session.disableDialogs = true
		session.clearTransactions()
	}

	private func makeCapitalist() async throws -> Capitalist {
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
		await capitalist.refreshEntitlements()

		#expect(!capitalist.status(of: "subscription.pro").grantsAccess)
		#expect(!capitalist.hasAccess(to: "pro"))
	}
}
