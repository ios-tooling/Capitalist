//
//  Entitlement.swift
//  Capitalist
//

import Foundation

/// A named capability a product unlocks (e.g. `"pro"`, `"ad_free"`).
///
/// Entitlements decouple features from SKUs. A product may declare the
/// entitlements it grants; if it declares none, the engine grants an
/// entitlement whose id equals the product's id, so feature-gating works
/// product-centrically with zero configuration.
public struct Entitlement: Hashable, Sendable, Codable, CustomStringConvertible, ExpressibleByStringLiteral {
	public let id: String

	public init(_ id: String) { self.id = id }
	public init(stringLiteral value: String) { self.id = value }

	public var description: String { id }
}
