//
//  CreateBatchRequest+Aliases.swift
//  OpenAI
//

import Foundation

/// Readable names for the generated cases, whose names the generator derives from the raw values.
///
/// `._sol_v1Videos` has no alias: the upstream spec marks `/v1/videos` as deprecated, because the Videos API shut
/// down on September 24, 2026 and batch creation no longer accepts it.
extension Components.Schemas.CreateBatchRequest.EndpointPayload {
    /// `/v1/responses`
    public static let responses: Self = ._sol_v1Responses
    /// `/v1/chat/completions`
    public static let chatCompletions: Self = ._sol_v1ChatCompletions
    /// `/v1/embeddings`
    public static let embeddings: Self = ._sol_v1Embeddings
    /// `/v1/completions`
    public static let completions: Self = ._sol_v1Completions
    /// `/v1/moderations`
    public static let moderations: Self = ._sol_v1Moderations
    /// `/v1/images/generations`
    public static let imagesGenerations: Self = ._sol_v1ImagesGenerations
    /// `/v1/images/edits`
    public static let imagesEdits: Self = ._sol_v1ImagesEdits
}

/// A readable name for the generated case, whose name the generator derives from the raw value.
extension Components.Schemas.CreateBatchRequest.CompletionWindowPayload {
    /// `24h`
    public static let twentyFourHours: Self = ._24h
}
