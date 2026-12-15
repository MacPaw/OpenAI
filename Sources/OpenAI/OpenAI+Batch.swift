//
//  OpenAI+Batch.swift
//  OpenAI
//

import Foundation

extension OpenAIProtocol {
    /// Uploads `requests` as a JSONL input file and creates a batch that runs them.
    ///
    /// The file is uploaded with `files.create(query:)` and the `batch` purpose, and the batch is created with
    /// `batches.create(query:)` and a completion window of 24 hours.
    ///
    /// - Parameters:
    ///   - requests: The requests to run. Each request's `url` should be `endpoint`.
    ///   - endpoint: The endpoint to be used for all requests in the batch.
    ///   - fileName: The name of the uploaded input file.
    ///   - metadata: Passed to the batch's ``Components/Schemas/CreateBatchRequest``.
    ///   - outputExpiresAfter: Passed to the batch's ``Components/Schemas/CreateBatchRequest``.
    /// - Returns: The created batch. Pass its `id` to ``OpenAI/waitForBatch(id:pollingInterval:timeout:)`` for the
    ///   results.
    public func submitBatch<Body: Encodable & Sendable>(
        _ requests: [BatchRequestLine<Body>],
        endpoint: Components.Schemas.CreateBatchRequest.EndpointPayload,
        fileName: String = "batch.jsonl",
        metadata: Components.Schemas.Metadata? = nil,
        outputExpiresAfter: Components.Schemas.BatchFileExpirationAfter? = nil
    ) async throws -> Components.Schemas.Batch {
        let file = try await files.create(query: CreateFileQuery(
            purpose: "batch",
            file: try encodeJSONL(requests),
            fileName: fileName,
            contentType: "application/jsonl"
        ))
        return try await batches.create(query: .init(
            inputFileId: file.id,
            endpoint: endpoint,
            completionWindow: .twentyFourHours,
            metadata: metadata,
            outputExpiresAfter: outputExpiresAfter
        ))
    }
}

// `waitForBatch` is on `OpenAI` rather than `OpenAIProtocol` because it decodes the output with
// `configuration.parsingOptions`, which `OpenAIProtocol` doesn't expose.
extension OpenAI {
    /// Polls a batch until it finishes, then downloads its output and error files.
    ///
    /// A batch finishes as `completed`, `expired`, `cancelled` or `failed`. For the first three, the lines of both
    /// files are returned, so the results of an expired or cancelled batch aren't lost. A `failed` batch has no
    /// output, so ``BatchWaitError/failed(_:)`` is thrown instead.
    ///
    /// The lines are decoded with `configuration.parsingOptions`, which
    /// ``BatchResponseLine/Response/decodeBody(as:)`` applies to their bodies too.
    ///
    /// - Parameters:
    ///   - id: The ID of the batch.
    ///   - pollingInterval: The time between status checks, in seconds. Must be greater than 0.
    ///   - timeout: The longest time to wait, in seconds. `nil` waits until the batch finishes. When it runs out,
    ///     ``BatchWaitError/timedOut(_:)`` is thrown.
    public func waitForBatch(
        id: String,
        pollingInterval: TimeInterval = 10,
        timeout: TimeInterval? = nil
    ) async throws -> BatchOutput {
        precondition(pollingInterval > 0, "pollingInterval must be greater than 0, got \(pollingInterval)")
        return try await waitForBatch(
            id: id,
            pollingInterval: pollingInterval,
            timeout: timeout,
            now: { Date() },
            sleep: { seconds in
                // Clamped to `Int64.max` nanoseconds (about 292 years): converting `.infinity`, or 2^64 nanoseconds or
                // more, to `UInt64` traps, and Swift runtimes before 6.2 pass the delay to `dispatch_time` as a signed
                // value, so a delay of 2^63 nanoseconds or more wraps negative and returns at once.
                let nanoseconds = seconds * 1_000_000_000
                try await Task.sleep(nanoseconds: nanoseconds < Double(Int64.max) ? UInt64(nanoseconds) : UInt64(Int64.max))
            }
        )
    }

    func waitForBatch(
        id: String,
        pollingInterval: TimeInterval,
        timeout: TimeInterval?,
        now: @Sendable () -> Date,
        sleep: @Sendable (TimeInterval) async throws -> Void
    ) async throws -> BatchOutput {
        let deadline = timeout.map { now().addingTimeInterval($0) }
        var batch = try await batches.retrieve(id: id)
        while !batch.status.isFinal {
            var interval = pollingInterval
            if let deadline {
                let remaining = deadline.timeIntervalSince(now())
                guard remaining > 0 else {
                    throw BatchWaitError.timedOut(batch)
                }
                interval = min(interval, remaining)
            }
            try await sleep(interval)
            batch = try await batches.retrieve(id: id)
        }

        guard batch.status != .failed else {
            throw BatchWaitError.failed(batch)
        }
        return BatchOutput(
            batch: batch,
            outputLines: try await batchFileLines(id: batch.outputFileId),
            errorLines: try await batchFileLines(id: batch.errorFileId)
        )
    }

    private func batchFileLines(id: String?) async throws -> [BatchResponseLine] {
        guard let id else {
            return []
        }
        let data = try await files.content(id: id)
        return try BatchResponseLine.decodeLines(from: data, parsingOptions: configuration.parsingOptions)
    }
}

private func encodeJSONL<Body>(_ requests: [BatchRequestLine<Body>]) throws -> Data {
    let encoder = JSONEncoder()
    var data = Data()
    for request in requests {
        data.append(try encoder.encode(request))
        data.append(UInt8(ascii: "\n"))
    }
    return data
}

private extension Components.Schemas.Batch.StatusPayload {
    var isFinal: Bool {
        switch self {
        case .completed, .failed, .expired, .cancelled:
            return true
        case .validating, .inProgress, .finalizing, .cancelling:
            return false
        }
    }
}
