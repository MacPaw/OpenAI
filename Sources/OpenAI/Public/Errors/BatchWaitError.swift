//
//  BatchWaitError.swift
//  OpenAI
//

import Foundation

/// Why ``OpenAI/waitForBatch(id:pollingInterval:timeout:)`` returned no output.
///
/// This is an error of the SDK's polling, about the batch as a whole. The spec's `BatchError`
/// (``Components/Schemas/BatchError``) is different: it is one of the errors the API lists in a batch's `errors`,
/// with `line` set when the error concerns a line of the input file.
public enum BatchWaitError: LocalizedError, Sendable {
    /// The batch didn't reach a final status before the timeout. The associated value is the batch as last retrieved.
    case timedOut(Components.Schemas.Batch)

    /// The batch's status is `failed`, so it has no output. The associated batch's `errors` say why.
    case failed(Components.Schemas.Batch)

    public var errorDescription: String? {
        switch self {
        case .timedOut(let batch):
            return "Batch \(batch.id) didn't finish before the timeout. Its status is \(batch.status.rawValue)."
        case .failed(let batch):
            let messages = batch.errors?.data?.compactMap(\.message) ?? []
            return (["Batch \(batch.id) failed."] + messages).joined(separator: " ")
        }
    }
}
