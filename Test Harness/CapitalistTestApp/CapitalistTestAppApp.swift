//
//  CapitalistTestAppApp.swift
//  CapitalistTestApp
//

import SwiftUI
import Capitalist

@main
struct CapitalistTestAppApp: App {
	@State private var capitalist = Capitalist.shared

	var body: some Scene {
		WindowGroup {
			ContentView()
				.environment(capitalist)
				.task {
					try? await capitalist.register(productIDs: SampleProducts.productIDs())
				}
		}
	}
}
