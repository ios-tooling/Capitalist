//
//  Phase.swift
//  Capitalist
//

import Foundation

/// What the engine is currently doing. Drives loading/disabled UI states.
public enum Phase: Sendable, Equatable {
	case idle
	case loading
	case purchasing(ProductID)
	case restoring

	public var isBusy: Bool { self != .idle }
}
