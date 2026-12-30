//
//  ResponsesEndpointProtocol.swift
//  OpenAI
//
//  Created by Oleksii Nezhyborets on 14.04.2025.
//

import Foundation

public protocol ResponsesEndpointProtocol: ResponsesEndpointModern {
    @discardableResult
    func createResponse(
        query: CreateModelResponseQuery,
        completion: @escaping @Sendable (Result<ResponseObject, Error>) -> Void
    ) -> CancellableRequest
    
    @discardableResult
    func createResponseStreaming(
        query: CreateModelResponseQuery,
        onResult: @escaping @Sendable (Result<ResponseStreamEvent, Error>) -> Void,
        completion: (@Sendable (Error?) -> Void)?
    ) -> CancellableRequest
    
    @discardableResult
    func retrieveResponse(
        query: RetrieveModelResponseQuery,
        completion: @escaping @Sendable (Result<ResponseObject, Error>) -> Void
    ) -> CancellableRequest
    
    @discardableResult
    func cancelResponse(
        id: String,
        completion: @escaping @Sendable (Result<ResponseObject, Error>) -> Void
    ) -> CancellableRequest

}
