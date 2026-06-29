//
//  CapitalistProduct.swift
//  Capitalist
//

import Foundation
import StoreKit

/// A registered product: the Capitalist identity (`id` + `entitlements`) joined
/// to its loaded `StoreKit.Product`. Display values pass through to StoreKit.
public struct CapitalistProduct: Identifiable, Sendable {
	public let id: ProductID
	public let entitlements: [Entitlement]
	public let storeProduct: StoreKit.Product?

	public init(id: ProductID, entitlements: [Entitlement], storeProduct: StoreKit.Product?) {
		self.id = id
		self.entitlements = entitlements
		self.storeProduct = storeProduct
	}

	public var displayName: String? { storeProduct?.displayName }
	public var displayPrice: String? { storeProduct?.displayPrice }
	public var price: Decimal? { storeProduct?.price }
	public var type: StoreKit.Product.ProductType? { storeProduct?.type }
	public var subscription: StoreKit.Product.SubscriptionInfo? { storeProduct?.subscription }
	public var isSubscription: Bool { storeProduct?.type == .autoRenewable }
	public var isLoaded: Bool { storeProduct != nil }
}
