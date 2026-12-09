//
//  StoreIntegrationTests+Session.swift
//  CapitalistTests
//
//  Keeping storekitd in step with the test session. On iOS 27 it answers
//  `Transaction` queries from a cache it refreshes on its own schedule, so
//  session changes (clearing, expiring) and finished or new transactions show
//  up late unless a test forces a sync.
//

import Testing
import Foundation
import StoreKit
import StoreKitTest

extension StoreIntegrationTests {
	/// Clear the session and wait until StoreKit reports nothing owned and
	/// nothing unfinished, so no purchase leaks from one test into the next.
	func resetStore() async throws -> Bool {
		session.clearTransactions()
		return try await eventually(timeout: .seconds(10)) {
			let owned = await ownedProductIDs(), unfinished = await unfinishedProductIDs()
			return owned.isEmpty && unfinished.isEmpty
		}
	}

	/// Whether `condition` comes to hold within `timeout`, syncing storekitd
	/// with the session before each check. Under StoreKit testing the sync
	/// talks only to the local session and never prompts for an account.
	func eventually(timeout: Duration = .seconds(5), _ condition: () async -> Bool) async throws -> Bool {
		let deadline = ContinuousClock.now.advanced(by: timeout)
		repeat {
			try await AppStore.sync()
			if await condition() { return true }
			try await Task.sleep(for: .milliseconds(100))
		} while ContinuousClock.now < deadline
		return false
	}

	func unfinishedProductIDs() async -> Set<String> {
		await productIDs(in: Transaction.unfinished)
	}

	func ownedProductIDs() async -> Set<String> {
		await productIDs(in: Transaction.currentEntitlements)
	}

	private func productIDs(in transactions: Transaction.Transactions) async -> Set<String> {
		var ids: Set<String> = []
		for await result in transactions {
			if case .verified(let transaction) = result { ids.insert(transaction.productID) }
		}
		return ids
	}
}
