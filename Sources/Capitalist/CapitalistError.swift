//
//  CapitalistError.swift
//  Capitalist
//

import Foundation

public enum CapitalistError: Error, Sendable, Equatable, LocalizedError {
	case productNotFound(ProductID)
	case productsNotLoaded
	case purchaseFailed(String)
	case unverifiedTransaction

	public var errorDescription: String? {
		switch self {
		case .productNotFound(let id): "No StoreKit product is loaded for \(id)."
		case .productsNotLoaded: "Products have not been loaded yet."
		case .purchaseFailed(let reason): "The purchase failed: \(reason)"
		case .unverifiedTransaction: "The transaction could not be verified."
		}
	}
}
