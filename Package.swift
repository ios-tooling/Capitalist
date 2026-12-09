// swift-tools-version: 6.0

import PackageDescription

let package = Package(
	name: "Capitalist",
	platforms: [
		.iOS(.v18),
		.macOS(.v15),
		.watchOS(.v11),
		.tvOS(.v18),
		.visionOS(.v2)
	],
	products: [
		.library(name: "Capitalist", targets: ["Capitalist"]),
		.library(name: "CapitalistUI", targets: ["CapitalistUI"]),
	],
	dependencies: [
		.package(url: "https://github.com/ios-tooling/Chronicle", from: "0.0.30"),
		.package(url: "https://github.com/ios-tooling/SharedSettings", from: "1.1.2"),
	],
	targets: [
		.target(
			name: "Capitalist",
			dependencies: [
				// Chronicle only supports iOS/macOS; gate it so watchOS/tvOS/visionOS still build.
				.product(name: "Chronicle", package: "Chronicle", condition: .when(platforms: [.iOS, .macCatalyst, .macOS])),
				.product(name: "SharedSettings", package: "SharedSettings"),
			]
		),
		.target(
			name: "CapitalistUI",
			dependencies: ["Capitalist"]
		),
		.testTarget(
			name: "CapitalistTests",
			dependencies: ["Capitalist", .product(name: "SharedSettings", package: "SharedSettings")],
			resources: [.copy("Products.storekit")]
		),
	]
)
