//
//  UnlistedPurchasesTests.swift
//  CapitalistTests
//
//  The rule that lets a just-verified purchase stand in until StoreKit reports
//  it. It must bridge that gap and nothing more: a purchase kept after a
//  refund or an expiry would be access the user no longer has.
//

import Testing
import Foundation
@testable import Capitalist

@Suite("Purchases StoreKit doesn't report yet")
struct UnlistedPurchasesTests {
	static let now = Date(timeIntervalSinceReferenceDate: 800_000_000)
	let now = UnlistedPurchasesTests.now
	let pro = VerifiedPurchase(productID: "com.app.pro")

	@Test("A verified purchase is owned before StoreKit reports it, however often the engine reconciles")
	func ownedBeforeStoreKitReportsIt() {
		var unlisted = UnlistedPurchases()
		unlisted.note(pro, at: now)
		#expect(unlisted.standingIn(beside: [], at: now) == [pro])
		#expect(unlisted.standingIn(beside: ["com.app.other"], at: now + 1) == [pro])
	}

	@Test("Once StoreKit reports a purchase it alone answers, so a later refund takes the product away")
	func refundAfterStoreKitReportsIt() {
		var unlisted = UnlistedPurchases()
		unlisted.note(pro, at: now)
		#expect(unlisted.standingIn(beside: ["com.app.pro"], at: now).isEmpty)
		#expect(unlisted.standingIn(beside: [], at: now).isEmpty)
	}

	@Test("A refund that arrives before StoreKit reports the purchase withdraws it")
	func refundBeforeStoreKitReportsIt() {
		var unlisted = UnlistedPurchases()
		unlisted.note(pro, at: now)
		unlisted.note(VerifiedPurchase(productID: "com.app.pro", revocationDate: now), at: now)
		#expect(unlisted.standingIn(beside: [], at: now).isEmpty)
	}

	@Test("A purchase stands in only briefly: past the limit StoreKit alone answers")
	func standsInOnlyBriefly() {
		var unlisted = UnlistedPurchases()
		unlisted.note(pro, at: now)
		#expect(unlisted.standingIn(beside: [], at: now + UnlistedPurchases.limit - 1) == [pro])
		#expect(unlisted.standingIn(beside: [], at: now + UnlistedPurchases.limit).isEmpty)
	}

	@Test("An unreported subscription is active until its period ends, and no longer")
	func subscriptionPeriodEnds() {
		var unlisted = UnlistedPurchases()
		let sub = VerifiedPurchase(productID: "com.app.sub", expirationDate: now + 30)
		unlisted.note(sub, at: now)
		#expect(unlisted.standingIn(beside: [], at: now) == [sub])
		#expect(sub.subscribedStatus == .subscribed(expires: now + 30, willAutoRenew: true))
		#expect(sub.subscribedStatus.grantsAccess)
		#expect(unlisted.standingIn(beside: [], at: now + 30).isEmpty)
	}

	@Test("A transaction StoreKit would not report as owned is never remembered", arguments: [
		VerifiedPurchase(productID: "com.app.coins", isConsumable: true),
		VerifiedPurchase(productID: "com.app.pro", revocationDate: now - 60),
		VerifiedPurchase(productID: "com.app.sub", isUpgraded: true, expirationDate: now + 60),
		VerifiedPurchase(productID: "com.app.sub", expirationDate: now - 60),
	])
	func grantsNothing(_ purchase: VerifiedPurchase) {
		var unlisted = UnlistedPurchases()
		unlisted.note(purchase, at: now)
		#expect(unlisted.standingIn(beside: [], at: now).isEmpty)
	}
}
