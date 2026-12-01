//
//  BatchRequestLine.swift
//  OpenAI
//

import Foundation

/// The per-line object of the batch input file
///
/// The spec has no schema for batch input lines, so this type is hand-written. `Body` is the request body of the
/// endpoint in `url`, such as ``ChatQuery`` for `.chatCompletions` or ``EmbeddingsQuery`` for `.embeddings`.
public struct BatchRequestLine<Body: Encodable & Sendable>: Encodable, Sendable {
    /// A developer-provided per-request id that will be used to match outputs to inputs. Must be unique for each
    /// request in a batch.
    public let customId: String

    /// The HTTP method to be used for the request. Currently only `POST` is supported.
    ///
    /// ``init(customId:url:body:)`` sets it to `POST`.
    public let method: String

    /// The OpenAI API relative URL to be used for the request.
    public let url: Components.Schemas.CreateBatchRequest.EndpointPayload

    /// The parameters in each line's `body` field are the same as the parameters for the underlying endpoint.
    public let body: Body

    public init(customId: String, url: Components.Schemas.CreateBatchRequest.EndpointPayload, body: Body) {
        self.customId = customId
        self.method = "POST"
        self.url = url
        self.body = body
    }

    enum CodingKeys: String, CodingKey {
        case customId = "custom_id"
        case method
        case url
        case body
    }
}
