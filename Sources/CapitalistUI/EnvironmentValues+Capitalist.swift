//
//  EnvironmentValues+Capitalist.swift
//  CapitalistUI
//

import SwiftUI
import Capitalist

@MainActor public extension View {
	/// Inject a `Capitalist` instance for descendants to read with
	/// `@Environment(Capitalist.self)`. Defaults to the shared instance.
	func capitalist(_ instance: Capitalist = .shared) -> some View {
		environment(instance)
	}
}
