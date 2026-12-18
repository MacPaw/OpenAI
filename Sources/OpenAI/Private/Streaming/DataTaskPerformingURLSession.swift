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
    private let dedicatedSession: URLSessionProtocol?
    
    init(urlRequest: URLRequest, urlSession: URLSessionProtocol) {
        self.task = urlSession.dataTask(with: urlRequest)
        self.dedicatedSession = urlSession
    }

    init(sharedSessionTask: URLSessionDataTaskProtocol) {
        self.task = sharedSessionTask
        self.dedicatedSession = nil
    }
    
    func performSession() {
        task.resume()
    }
    
    func invalidateAndCancel() {
        task.cancel()
        dedicatedSession?.finishTasksAndInvalidate()
    }
    
    func finishTasksAndInvalidate() {
        dedicatedSession?.finishTasksAndInvalidate()
    }
}
