//
//  CapitalistProductDescribing.swift
//  Capitalist
//

import Foundation

/// Conform an app's product enum to this to register products type-safely:
///
/// ```swift
/// enum MyProduct: String, CapitalistProductDescribing {
///     case pro = "com.app.pro", lifetime = "com.app.lifetime"
///     var entitlements: [Entitlement] { [.init("pro")] }
/// }
/// ```
///
/// Runtime / server-driven identifiers are supported via
/// ``Capitalist/register(productIDs:entitlements:)`` — no conformance needed.
public protocol CapitalistProductDescribing: Sendable {
	var productID: ProductID { get }
	var entitlements: [Entitlement] { get }
}

public extension CapitalistProductDescribing {
	/// Default: a product grants no named entitlements, so the engine falls
	/// back to an entitlement equal to its own id.
	var entitlements: [Entitlement] { [] }
}

/// String-backed enums get their `productID` for free from the raw value.
public extension CapitalistProductDescribing where Self: RawRepresentable, Self.RawValue == String {
	var productID: ProductID { ProductID(rawValue) }
}
