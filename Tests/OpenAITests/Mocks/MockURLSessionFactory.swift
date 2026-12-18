//
//  File.swift
//  OpenAI
//
//  Created by Oleksii Nezhyborets on 10.03.2025.
//

import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import OpenAI

class MockURLSessionFactory: URLSessionFactory, @unchecked Sendable {
    var urlSession: URLSessionMock = .init()
    
    func makeSession(for request: URLRequest, delegate: URLSessionDataDelegateProtocol) -> DataTaskPerformingURLSession {
        urlSession.delegate = delegate
        return DataTaskPerformingURLSession(urlRequest: request, urlSession: urlSession)
    }
}
