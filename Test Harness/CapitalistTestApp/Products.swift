//
//  Products.swift
//  CapitalistTestApp
//

import Foundation
import Capitalist

enum SampleProducts {
	/// The product id → emoji map from the bundled plist.
	static let displayMap: [String: String] = {
		guard let path = Bundle.main.path(forResource: "Products", ofType: "plist"),
			  let data = FileManager.default.contents(atPath: path),
			  let dict = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: String]
		else { return [:] }
		return dict
	}()

	static func productIDs() -> [ProductID] {
		displayMap.keys.map { ProductID($0) }
	}

	static func emoji(for id: ProductID) -> String {
		displayMap[id.rawValue] ?? "🛒"
	}
}
