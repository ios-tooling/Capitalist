//
//  View+Entitlement.swift
//  CapitalistUI
//

import SwiftUI
import Capitalist

@MainActor public extension View {
	/// Invokes `action` once on appearance and again whenever the user's access
	/// to `entitlement` changes. Tracks `Capitalist`'s observable state.
	func onEntitlementChange(_ entitlement: Entitlement, using capitalist: Capitalist = .shared, perform action: @escaping (Bool) -> Void) -> some View {
		modifier(EntitlementChangeModifier(entitlement: entitlement, capitalist: capitalist, action: action))
	}
}

private struct EntitlementChangeModifier: ViewModifier {
	let entitlement: Entitlement
	let capitalist: Capitalist
	let action: (Bool) -> Void

	func body(content: Content) -> some View {
		let hasAccess = capitalist.hasAccess(to: entitlement)
		content
			.onAppear { action(hasAccess) }
			.onChange(of: hasAccess) { _, newValue in action(newValue) }
	}
}
