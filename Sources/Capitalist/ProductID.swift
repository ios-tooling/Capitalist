//
//  ProductID.swift
//  Capitalist
//

import Foundation

/// A product identifier. String-backed so it works both as a compile-time
/// `enum` case (via ``CapitalistProductDescribing``) and as a value built at
/// runtime from server-driven data — both flow through the same engine APIs.
public struct ProductID: Hashable, Sendable, RawRepresentable, Codable, CustomStringConvertible, ExpressibleByStringLiteral {
	public let rawValue: String

	public init(rawValue: String) { self.rawValue = rawValue }
	public init(_ rawValue: String) { self.rawValue = rawValue }
	public init(stringLiteral value: String) { self.rawValue = value }

	public var description: String { rawValue }
}
