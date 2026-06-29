//
//  CoreTypeTests.swift
//  CapitalistTests
//

import Testing
import Foundation
@testable import Capitalist

@Suite("Core value types")
struct CoreTypeTests {
	@Test("Subscription status gates access correctly")
	func subscriptionAccess() {
		let future = Date(timeIntervalSinceNow: 1000)
		#expect(SubscriptionStatus.subscribed(expires: future, willAutoRenew: true).grantsAccess)
		#expect(SubscriptionStatus.inGracePeriod(expires: future).grantsAccess)
		// Billing retry means the user must NOT have access — the whole point of
		// distinguishing it from grace period.
		#expect(!SubscriptionStatus.inBillingRetry.grantsAccess)
		#expect(!SubscriptionStatus.expired(at: future).grantsAccess)
		#expect(!SubscriptionStatus.revoked(at: future).grantsAccess)
		#expect(!SubscriptionStatus.notSubscribed.grantsAccess)
	}

	@Test("Consumable ledger dedupes by transaction id")
	func consumableLedger() {
		var ledger = ConsumableLedger()
		ledger.record(productID: "coins", date: Date(timeIntervalSince1970: 0), transactionID: "tx1")
		ledger.record(productID: "coins", date: Date(timeIntervalSince1970: 0), transactionID: "tx1") // dup
		ledger.record(productID: "coins", date: Date(timeIntervalSince1970: 1), transactionID: "tx2")
		// A consumable bought twice must count twice; a redelivered transaction must not.
		#expect(ledger.count(of: "coins") == 2)
		#expect(ledger.count(of: "gems") == 0)
	}

	@Test("Identifiers and entitlements accept string literals")
	func stringLiterals() {
		let id: ProductID = "com.app.pro"
		let ent: Entitlement = "pro"
		#expect(id.rawValue == "com.app.pro")
		#expect(ent.id == "pro")
		#expect(Set([id, "com.app.pro"]).count == 1)
	}
}

enum SampleProduct: String, CapitalistProductDescribing {
	case pro = "com.app.pro"
	case coins = "com.app.coins"
	var entitlements: [Entitlement] {
		switch self {
		case .pro: ["premium"]
		case .coins: []
		}
	}
}

@Suite("Entitlement resolution") @MainActor
struct EntitlementTests {
	@Test("String enums derive their product id")
	func enumProductID() {
		#expect(SampleProduct.pro.productID == "com.app.pro")
		#expect(SampleProduct.coins.entitlements.isEmpty)
	}

	@Test("Hybrid default grants an entitlement equal to the product id")
	func hybridDefault() {
		let capitalist = Capitalist()
		capitalist.registeredEntitlements["com.app.pro"] = ["premium"]
		capitalist.registeredEntitlements["com.app.coins"] = []
		// Declared mapping wins.
		#expect(capitalist.entitlements(for: "com.app.pro") == ["premium"])
		// Declared-but-empty falls back to the product's own id (hybrid default).
		#expect(capitalist.entitlements(for: "com.app.coins") == ["com.app.coins"])
		// Never-registered id also falls back to its own id.
		#expect(capitalist.entitlements(for: "com.app.unknown") == ["com.app.unknown"])
	}
}
