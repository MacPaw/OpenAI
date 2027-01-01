//
//  LinuxURLSessionFactory.swift
//  OpenAI
//

#if canImport(FoundationNetworking)
import Foundation
import FoundationNetworking

/// Runs every stream on one `URLSession` that is never invalidated.
///
/// This is a temporary workaround. See `makeDefaultURLSessionFactory()` for the reason and for when to remove it.
struct LinuxURLSessionFactory: URLSessionFactory {
    static let shared = LinuxURLSessionFactory()

    private let router = StreamDelegateRouter()
    private let session: URLSession

    init(configuration: URLSessionConfiguration = .default) {
        // The default limit is six connections per host. All clients share this session, so with HTTP/1.1 six
        // long-lived streams would block the seventh. FoundationNetworking passes the value to libcurl, which
        // treats zero as unlimited: https://curl.se/libcurl/c/CURLMOPT_MAX_HOST_CONNECTIONS.html
        configuration.httpMaximumConnectionsPerHost = 0
        session = URLSession(configuration: configuration, delegate: router, delegateQueue: nil)
    }

    func makeUrlSession(delegate: URLSessionDataDelegateProtocol) -> URLSessionProtocol {
        SharedURLSessionStream(session: session, router: router, delegate: delegate)
    }
}

/// One stream's view of the shared session. Cancelling it cancels the stream's own tasks and leaves the session open.
private final class SharedURLSessionStream: URLSessionProtocol, @unchecked Sendable {
    private let session: URLSession
    private let router: StreamDelegateRouter

    private let lock = NSLock()
    /// Held only until the stream's task starts. From then on the router owns it and releases it on completion, so
    /// a cancellation handle that is kept after the stream ends does not retain the callbacks.
    private var delegate: URLSessionDataDelegateProtocol?
    private var tasks: [URLSessionDataTask] = []
    private var isCancelled = false

    init(session: URLSession, router: StreamDelegateRouter, delegate: URLSessionDataDelegateProtocol) {
        self.session = session
        self.router = router
        self.delegate = delegate
    }

    func dataTask(with request: URLRequest) -> URLSessionDataTaskProtocol {
        let task = session.dataTask(with: request) as URLSessionDataTask
        if let delegate = takeDelegate() {
            router.register(delegate, for: task)
        }
        return track(task)
    }

    func dataTask(with request: URLRequest, completionHandler: @escaping @Sendable (Data?, URLResponse?, Error?) -> Void) -> URLSessionDataTaskProtocol {
        track(session.dataTask(with: request, completionHandler: completionHandler) as URLSessionDataTask)
    }

    func data(for request: URLRequest, delegate: (any URLSessionTaskDelegate)?) async throws -> (Data, URLResponse) {
        try await session.data(for: request, delegate: delegate)
    }

    func invalidateAndCancel() {
        lock.lock()
        isCancelled = true
        let tasks = self.tasks
        lock.unlock()
        tasks.forEach { $0.cancel() }
    }

    func finishTasksAndInvalidate() {
        // The tasks finish by themselves, and the shared session has to stay open.
    }

    private func takeDelegate() -> URLSessionDataDelegateProtocol? {
        lock.lock()
        defer { lock.unlock() }
        defer { delegate = nil }
        return delegate
    }

    private func track(_ task: URLSessionDataTask) -> URLSessionDataTask {
        lock.lock()
        tasks.append(task)
        let isCancelled = self.isCancelled
        lock.unlock()
        if isCancelled {
            task.cancel()
        }
        return task
    }
}

/// Passes the shared session's callbacks to the stream that owns the task, and releases that stream on completion.
private final class StreamDelegateRouter: NSObject, URLSessionDataDelegate, @unchecked Sendable {
    private let lock = NSLock()
    private var delegates: [Int: URLSessionDataDelegateProtocol] = [:]

    func register(_ delegate: URLSessionDataDelegateProtocol, for task: URLSessionTask) {
        lock.lock()
        defer { lock.unlock() }
        delegates[task.taskIdentifier] = delegate
    }

    private func delegate(for task: URLSessionTask) -> URLSessionDataDelegateProtocol? {
        lock.lock()
        defer { lock.unlock() }
        return delegates[task.taskIdentifier]
    }

    private func removeDelegate(for task: URLSessionTask) -> URLSessionDataDelegateProtocol? {
        lock.lock()
        defer { lock.unlock() }
        return delegates.removeValue(forKey: task.taskIdentifier)
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        removeDelegate(for: task)?.urlSession(session, task: task, didCompleteWithError: error)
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
