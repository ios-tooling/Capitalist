//
//  ConsumableLedger.swift
//  Capitalist
//

import Foundation

/// Records consumable purchases (which StoreKit doesn't retain as entitlements)
/// so apps can grant/replay them. Deduplicated by transaction id.
public struct ConsumableLedger: Sendable, Equatable, Codable {
	public struct Entry: Sendable, Equatable, Codable, Identifiable {
		public let id: String          // StoreKit transaction id
		public let productID: ProductID
		public let date: Date
	}

	public private(set) var entries: [Entry] = []

	public init() {}

	mutating func record(productID: ProductID, date: Date, transactionID: String) {
		guard !entries.contains(where: { $0.id == transactionID }) else { return }
		entries.append(Entry(id: transactionID, productID: productID, date: date))
	}

	public func count(of productID: ProductID) -> Int {
		entries.filter { $0.productID == productID }.count
	}
}
