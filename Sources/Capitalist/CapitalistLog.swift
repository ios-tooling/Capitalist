//
//  CapitalistLog.swift
//  Capitalist
//
//  Thin façade over Chronicle (iOS/macOS). On platforms where Chronicle is
//  unavailable it falls back to os.Logger so nothing crashes or is lost.
//

import Foundation
import os

#if canImport(Chronicle)
import Chronicle
#endif

enum CapitalistLog {
	static let logger = Logger(subsystem: "Capitalist", category: "store")

	static func event(_ name: String, _ detail: String? = nil) {
		#if canImport(Chronicle)
		Chronicle.track(name, description: detail)
		#else
		logger.info("\(name, privacy: .public): \(detail ?? "", privacy: .public)")
		#endif
	}

	static func error(_ error: Error, _ detail: String? = nil) {
		#if canImport(Chronicle)
		Chronicle.error(error, description: detail)
		#else
		logger.error("\(detail ?? "error", privacy: .public): \(String(describing: error), privacy: .public)")
		#endif
	}
}
