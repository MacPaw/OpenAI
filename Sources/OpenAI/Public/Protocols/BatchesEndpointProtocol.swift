//
//  BatchesEndpointProtocol.swift
//  OpenAI
//

import Foundation

/// Create large batches of API requests to run asynchronously.
///
/// [Batch API reference](https://platform.openai.com/docs/api-reference/batch)
public protocol BatchesEndpointProtocol: BatchesEndpointModern {
    /// Creates and executes a batch from an uploaded file of requests
    @discardableResult
    func create(
        query: Components.Schemas.CreateBatchRequest,
        completion: @escaping @Sendable (Result<Components.Schemas.Batch, Error>) -> Void
    ) -> CancellableRequest

    /// Retrieves a batch.
    /// - Parameter id: The ID of the batch to retrieve.
    @discardableResult
    func retrieve(
        id: String,
        completion: @escaping @Sendable (Result<Components.Schemas.Batch, Error>) -> Void
    ) -> CancellableRequest

    /// List your organization's batches.
    @discardableResult
    func list(
        query: ListBatchesQuery,
        completion: @escaping @Sendable (Result<Components.Schemas.ListBatchesResponse, Error>) -> Void
    ) -> CancellableRequest

    /// Cancels an in-progress batch. The batch will be in status `cancelling` for up to 10 minutes, before changing to
    /// `cancelled`, where it will have partial results (if any) available in the output file.
    /// - Parameter id: The ID of the batch to cancel.
    @discardableResult
    func cancel(
        id: String,
        completion: @escaping @Sendable (Result<Components.Schemas.Batch, Error>) -> Void
    ) -> CancellableRequest
}

extension BatchesEndpointProtocol {
    /// Lists batches with the API's default parameters: ``ListBatchesQuery`` with no values set.
    @discardableResult
    public func list(
        completion: @escaping @Sendable (Result<Components.Schemas.ListBatchesResponse, Error>) -> Void
    ) -> CancellableRequest {
        list(query: .init(), completion: completion)
    }
}
