//
//  TransactionVerifier.swift
//  Capitalist
//

import Foundation
import StoreKit

/// Unwraps StoreKit 2's on-device cryptographic verification. Validation is
/// on-device only by design — there is no server round-trip.
enum TransactionVerifier {
	/// Returns the verified transaction, or throws if StoreKit couldn't verify it.
	static func verified(_ result: VerificationResult<Transaction>) throws -> Transaction {
		switch result {
		case .verified(let transaction):
			return transaction
		case .unverified(_, let error):
			CapitalistLog.error(error, "Unverified transaction")
			throw CapitalistError.unverifiedTransaction
		}
	}

	/// Best-effort payload extraction for already-trusted server payloads
	/// (e.g. subscription status), tolerating either verification outcome.
	static func payload<T>(_ result: VerificationResult<T>) -> T? {
		switch result {
		case .verified(let value): value
		case .unverified(let value, _): value
		}
	}
}
