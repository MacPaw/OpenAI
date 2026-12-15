//
//  BatchesEndpointCombine.swift
//  OpenAI
//

#if canImport(Combine)
import Combine
import Foundation

public protocol BatchesEndpointCombine: Sendable {
    /// Creates and executes a batch from an uploaded file of requests
    func create(query: Components.Schemas.CreateBatchRequest) -> AnyPublisher<Components.Schemas.Batch, Error>

    /// Retrieves a batch.
    /// - Parameter id: The ID of the batch to retrieve.
    func retrieve(id: String) -> AnyPublisher<Components.Schemas.Batch, Error>

    /// List your organization's batches.
    func list(query: ListBatchesQuery) -> AnyPublisher<Components.Schemas.ListBatchesResponse, Error>

    /// Cancels an in-progress batch. The batch will be in status `cancelling` for up to 10 minutes, before changing to
    /// `cancelled`, where it will have partial results (if any) available in the output file.
    /// - Parameter id: The ID of the batch to cancel.
    func cancel(id: String) -> AnyPublisher<Components.Schemas.Batch, Error>
}

extension BatchesEndpointCombine {
    /// Lists batches with the API's default parameters: ``ListBatchesQuery`` with no values set.
    public func list() -> AnyPublisher<Components.Schemas.ListBatchesResponse, Error> {
        list(query: .init())
    }
}
#endif
