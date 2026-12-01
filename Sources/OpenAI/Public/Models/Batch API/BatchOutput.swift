//
//  BatchOutput.swift
//  OpenAI
//

import Foundation

/// A finished batch and the lines of its output and error files, as returned by
/// ``OpenAI/waitForBatch(id:pollingInterval:timeout:)``.
public struct BatchOutput: Equatable, Sendable {
    /// The batch as last retrieved. Its status is `completed`, `expired` or `cancelled`.
    public let batch: Components.Schemas.Batch

    /// The lines of the batch's output file (`outputFileId`), or none if the batch has no output file.
    public let outputLines: [BatchResponseLine]

    /// The lines of the batch's error file (`errorFileId`), or none if the batch has no error file.
    ///
    /// Batches that do not complete in time eventually move to an expired state; unfinished requests within that
    /// batch are cancelled, and any responses to completed requests are made available via the batch's output file.
    /// Expired requests will be written to your error file.
    public let errorLines: [BatchResponseLine]

    public init(batch: Components.Schemas.Batch, outputLines: [BatchResponseLine], errorLines: [BatchResponseLine]) {
        self.batch = batch
        self.outputLines = outputLines
        self.errorLines = errorLines
    }
}
