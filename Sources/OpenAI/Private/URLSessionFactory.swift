//
//  URLSessionFactory.swift
//  OpenAI
//
//  Created by Oleksii Nezhyborets on 10.03.2025.
//

import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

protocol URLSessionFactory: Sendable {
    func makeSession(for request: URLRequest, delegate: URLSessionDataDelegateProtocol) -> DataTaskPerformingURLSession
}

struct FoundationURLSessionFactory: URLSessionFactory {
    // Keep libcurl's multi handle alive even when the last active stream is cancelled.
    static let shared = FoundationURLSessionFactory()

    #if canImport(FoundationNetworking)
    private let forwarder = SharedStreamingDelegate()
    private let session: URLSession

    init(configuration: URLSessionConfiguration = .default) {
        session = URLSession(configuration: configuration, delegate: forwarder, delegateQueue: nil)
    }

    func makeSession(for request: URLRequest, delegate: URLSessionDataDelegateProtocol) -> DataTaskPerformingURLSession {
        let task = session.dataTask(with: request) as URLSessionDataTask
        forwarder.register(delegate, for: task)
        return DataTaskPerformingURLSession(sharedSessionTask: task)
    }
    #else
    func makeSession(for request: URLRequest, delegate: URLSessionDataDelegateProtocol) -> DataTaskPerformingURLSession {
        let forwarder = URLSessionDataDelegateForwarder(target: delegate)
        let session = URLSession(configuration: .default, delegate: forwarder, delegateQueue: nil)
        return DataTaskPerformingURLSession(urlRequest: request, urlSession: session)
    }
    #endif
}

#if canImport(FoundationNetworking)
private final class SharedStreamingDelegate: NSObject, URLSessionDataDelegate, @unchecked Sendable {
    private let lock = NSLock()
    private var delegates: [Int: URLSessionDataDelegateProtocol] = [:]

    func register(_ delegate: URLSessionDataDelegateProtocol, for task: URLSessionTask) {
        lock.withLock { delegates[task.taskIdentifier] = delegate }
    }

    private func delegate(for task: URLSessionTask) -> URLSessionDataDelegateProtocol? {
        lock.withLock { delegates[task.taskIdentifier] }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        let delegate = lock.withLock { delegates.removeValue(forKey: task.taskIdentifier) }
        delegate?.urlSession(session, task: task, didCompleteWithError: error)
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        delegate(for: dataTask)?.urlSession(session, dataTask: dataTask, didReceive: data)
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive response: URLResponse, completionHandler: @escaping @Sendable (URLSession.ResponseDisposition) -> Void) {
        guard let delegate = delegate(for: dataTask) else { return completionHandler(.cancel) }
        delegate.urlSession(session, dataTask: dataTask, didReceive: response, completionHandler: completionHandler)
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didReceive challenge: URLAuthenticationChallenge, completionHandler: @escaping @Sendable (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        guard let delegate = delegate(for: task) else { return completionHandler(.performDefaultHandling, nil) }
        delegate.urlSession(session, didReceive: challenge, completionHandler: completionHandler)
    }
}
#endif
