//
//  DataTaskPerformingURLSession.swift
//  OpenAI
//
//  Created by Oleksii Nezhyborets on 11.03.2025.
//

import Foundation

#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

final class DataTaskPerformingURLSession: Sendable, PerformableSession, InvalidatableSession {
    private let task: URLSessionDataTaskProtocol
    private let urlSession: URLSessionProtocol
    
    init(urlRequest: URLRequest, urlSession: URLSessionProtocol) {
        self.task = urlSession.dataTask(with: urlRequest)
        self.urlSession = urlSession
    }
    
    func performSession() {
        task.resume()
    }
    
    func invalidateAndCancel() {
        // Let the cancelled transfer drain before the session releases its delegate.
        task.cancel()
        urlSession.finishTasksAndInvalidate()
    }
    
    func finishTasksAndInvalidate() {
        urlSession.finishTasksAndInvalidate()
    }
}
