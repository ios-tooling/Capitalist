//
//  PurchaseListingTests.swift
//  CapitalistTests
//
//  A product must be owned the moment its purchase returns. On macOS StoreKit
//  handed back the verified transaction a moment before
//  `Transaction.currentEntitlements` listed it, and the engine, which
//  reconciled from that list alone, reported `.purchased` with nothing owned:
//  a paywall went on offering what had just been bought.
//
//  Hosted in the harness app like the integration suite, and run where that
//  suite can't: on macOS, the one place the late listing has been seen. Nothing
//  here calls `AppStore.sync()`. On iOS the integration suite's purchase tests
//  make the same check, and two suites sharing one test store would clear each
//  other's purchases.
//

import Testing
import Foundation
import StoreKit
import StoreKitTest
import Capitalist

/// Hosted in an app, on macOS. See `storeKitTestingAvailable` for the rest.
let hostedOnMac: Bool = {
	#if os(macOS)
		Bundle.main.bundleURL.pathExtension == "app"
	#else
		false
	#endif
}()

@MainActor
@Suite("Ownership right after a purchase", .serialized, .enabled(if: hostedOnMac), .timeLimit(.minutes(1)))
final class PurchaseListingTests {
	let session: SKTestSession
	let car: ProductID = "nonconsumable.car"

	init() async throws {
		#if SWIFT_PACKAGE
			let bundle = Bundle.module
		#else
			let bundle = Bundle(for: PurchaseListingTests.self)
		#endif
		session = try SKTestSession(contentsOf: bundle.url(forResource: "Products", withExtension: "storekit")!)
		session.disableDialogs = true
		session.clearTransactions()
		try #require(await comesToHold { await self.listedProductIDs().isEmpty }, "The StoreKit test session did not clear")
	}

	func makeCapitalist() async throws -> Capitalist {
		let capitalist = Capitalist()
		try await capitalist.register(productIDs: [car, "subscription.pro"], entitlements: ["subscription.pro": ["pro"]])
		// The harness app asks StoreKit for its products at launch, before this
		// session exists. The first time on a machine StoreKit then has none
		// for as long as the app runs; from the next launch on they are there.
		try #require(capitalist.products[car] != nil, "StoreKit has no test products yet. Run the tests again.")
		return capitalist
	}

	@Test("A product is owned the moment its purchase returns")
	func ownedWhenThePurchaseReturns() async throws {
		let capitalist = try await makeCapitalist()
		#expect(try await capitalist.purchase(car) == .purchased(car))
		#expect(capitalist.hasPurchased(car))
		#expect(capitalist.hasAccess(to: "nonconsumable.car"))
	}

	@Test("It stays owned through a reconcile made before StoreKit lists it, and after")
	func ownedThroughAnEarlyReconcile() async throws {
		let capitalist = try await makeCapitalist()
		try await capitalist.purchase(car)
		await capitalist.refreshEntitlements()
		#expect(capitalist.hasPurchased(car))

		try #require(await comesToHold { await self.listedProductIDs().contains(self.car.rawValue) })
		await capitalist.refreshEntitlements()
		#expect(capitalist.hasPurchased(car))
	}

	@Test("A subscription is active the moment its purchase returns")
	func subscribedWhenThePurchaseReturns() async throws {
		let capitalist = try await makeCapitalist()
		try await capitalist.purchase("subscription.pro")
		#expect(capitalist.hasAccess(to: "pro"))
		#expect(capitalist.status(of: "subscription.pro").grantsAccess)
	}

	/// Whether `condition` comes to hold within `timeout`. It is polled and
	/// StoreKit is never synced: on macOS a sync reaches the real sandbox and
	/// asks for an Apple ID.
	func comesToHold(within timeout: Duration = .seconds(10), _ condition: () async -> Bool) async throws -> Bool {
		let deadline = ContinuousClock.now.advanced(by: timeout)
		repeat {
			if await condition() { return true }
			try await Task.sleep(for: .milliseconds(100))
		} while ContinuousClock.now < deadline
		return false
	}

	/// The products StoreKit itself lists as owned.
	func listedProductIDs() async -> Set<String> {
		var listed: Set<String> = []
		for await case .verified(let transaction) in Transaction.currentEntitlements { listed.insert(transaction.productID) }
		return listed
	}
}
