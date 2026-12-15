//
//  BatchesEndpointAsync.swift
//  OpenAI
//

import Foundation

public protocol BatchesEndpointAsync: Sendable {
    /// Creates and executes a batch from an uploaded file of requests
    func create(query: Components.Schemas.CreateBatchRequest) async throws -> Components.Schemas.Batch

    /// Retrieves a batch.
    /// - Parameter id: The ID of the batch to retrieve.
    func retrieve(id: String) async throws -> Components.Schemas.Batch

    /// List your organization's batches.
    func list(query: ListBatchesQuery) async throws -> Components.Schemas.ListBatchesResponse

    /// Cancels an in-progress batch. The batch will be in status `cancelling` for up to 10 minutes, before changing to
    /// `cancelled`, where it will have partial results (if any) available in the output file.
    /// - Parameter id: The ID of the batch to cancel.
    func cancel(id: String) async throws -> Components.Schemas.Batch
}

extension BatchesEndpointAsync {
    /// Lists batches with the API's default parameters: ``ListBatchesQuery`` with no values set.
    public func list() async throws -> Components.Schemas.ListBatchesResponse {
        try await list(query: .init())
    }
}
