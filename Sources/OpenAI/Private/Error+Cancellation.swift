//
//  Error+Cancellation.swift
//  OpenAI
//

import Foundation

extension Error {
    /// Whether the error represents a cancelled request, either from URLSession or from Swift Concurrency.
    var isCancellation: Bool {
        switch self {
        case URLError.cancelled, is CancellationError:
            return true
        default:
            return false
        }
    }
}
