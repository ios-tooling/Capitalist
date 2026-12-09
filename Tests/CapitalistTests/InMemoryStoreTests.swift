//
//  InMemoryStoreTests.swift
//  CapitalistTests
//
//  Drives the engine against the in-memory fake store — hermetic, so these
//  run everywhere, including under `swift test`.
//

import Testing
import Foundation
@testable import Capitalist

@Suite("In-memory store") @MainActor
struct InMemoryStoreTests {
	let store = InMemoryStore(products: ["com.app.pro", "com.app.lifetime", "com.app.sub"])

	private func makeCapitalist() async throws -> Capitalist {
		let capitalist = Capitalist(store: store)
		try await capitalist.register(productIDs: ["com.app.pro", "com.app.lifetime", "com.app.sub"], entitlements: ["com.app.sub": ["premium"]])
		return capitalist
	}

	@Test("Purchasing grants ownership and entitlements (hybrid default and declared mapping)")
	func purchaseGrants() async throws {
		let capitalist = try await makeCapitalist()
		#expect(capitalist.hasLoadedProducts)
		#expect(try await capitalist.purchase("com.app.pro") == .purchased("com.app.pro"))
		#expect(try await capitalist.purchase("com.app.sub") == .purchased("com.app.sub"))
		#expect(store.ownedProductIDs == ["com.app.pro", "com.app.sub"])
		#expect(capitalist.hasPurchased("com.app.pro"))
		#expect(capitalist.hasAccess(to: "com.app.pro"))
		#expect(capitalist.hasAccess(to: "premium"))
		#expect(!capitalist.hasAccess(to: "com.app.sub"))
		#expect(capitalist.phase == .idle)
	}

	@Test("Pending and cancelled purchases grant nothing")
	func pendingAndCancel() async throws {
		let capitalist = try await makeCapitalist()
		store.purchaseBehavior = .pending
		#expect(try await capitalist.purchase("com.app.pro") == .pending)
		store.purchaseBehavior = .cancel
		#expect(try await capitalist.purchase("com.app.pro") == .cancelled)
		#expect(!capitalist.hasPurchased("com.app.pro"))
		#expect(capitalist.lastError == nil)
	}

	@Test("A failing purchase throws and surfaces lastError")
	func failure() async throws {
		let capitalist = try await makeCapitalist()
		store.purchaseBehavior = .fail(.purchaseFailed("declined"))
		await #expect(throws: CapitalistError.purchaseFailed("declined")) { try await capitalist.purchase("com.app.pro") }
		#expect(capitalist.lastError == .purchaseFailed("declined"))
		#expect(!capitalist.hasPurchased("com.app.pro"))
		#expect(capitalist.phase == .idle)
	}

	@Test("Purchasing a product that isn't loaded throws productNotFound")
	func productNotFound() async throws {
		let capitalist = try await makeCapitalist()
		await #expect(throws: CapitalistError.productNotFound("com.app.other")) { try await capitalist.purchase("com.app.other") }
		#expect(capitalist.lastError == .productNotFound("com.app.other"))
	}

	@Test("A grant made elsewhere is picked up by restore, which syncs")
	func grantAndRestore() async throws {
		let capitalist = try await makeCapitalist()
		store.grant("com.app.lifetime")
		#expect(!capitalist.hasPurchased("com.app.lifetime"))   // no listener: silent until reconciled
		try await capitalist.restore()
		#expect(store.syncCount == 1)
		#expect(capitalist.hasAccess(to: "com.app.lifetime"))
	}

	@Test("A revocation drops access on refreshEntitlements, which never fetches")
	func revokeAndRefresh() async throws {
		let capitalist = try await makeCapitalist()
		try await capitalist.purchase("com.app.pro")
		let fetches = store.productFetchCount
		store.revoke("com.app.pro")
		await capitalist.refreshEntitlements()
		#expect(!capitalist.hasAccess(to: "com.app.pro"))
		#expect(store.productFetchCount == fetches)
	}

	@Test("A failed product fetch still reconciles, then throws")
	func failedFetchReconciles() async throws {
		let capitalist = Capitalist(store: store)
		store.grant("com.app.pro")
		store.failsProductFetch = true
		await #expect(throws: CapitalistError.self) { try await capitalist.register(productIDs: ["com.app.pro"]) }
		#expect(store.productFetchCount == 1)
		#expect(capitalist.lastError != nil)
		#expect(!capitalist.hasLoadedProducts)
		#expect(capitalist.hasAccess(to: "com.app.pro"))
	}
}
