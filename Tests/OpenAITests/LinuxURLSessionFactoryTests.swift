//
//  LinuxURLSessionFactoryTests.swift
//  OpenAI
//

#if canImport(FoundationNetworking)
import Foundation
import FoundationNetworking
import XCTest
@testable import OpenAI

final class LinuxURLSessionFactoryTests: XCTestCase {
    private var configuration: URLSessionConfiguration!
    private var factory: LinuxURLSessionFactory!

    override func setUp() {
        super.setUp()
        configuration = .ephemeral
        configuration.protocolClasses = [StreamProtocol.self]
        factory = LinuxURLSessionFactory(configuration: configuration)
    }

    func testStreamsUseTheSharedFactoryByDefault() {
        XCTAssertTrue(makeDefaultURLSessionFactory() is LinuxURLSessionFactory)
    }

    func testConnectionsPerHostAreUnlimited() {
        XCTAssertEqual(configuration.httpMaximumConnectionsPerHost, 0)
    }

    func testCancellingOneStreamKeepsTheOthersRunning() throws {
        let first = StreamDelegate()
        let second = StreamDelegate()
        let firstStream = startStream("first", delegate: first)
        let secondStream = startStream("second", delegate: second)
        wait(for: [first.receivedChunk(1), second.receivedChunk(1)], timeout: 5)
        XCTAssertTrue(try XCTUnwrap(first.session) === second.session)

        firstStream.invalidateAndCancel()
        wait(for: [first.completed], timeout: 5)
        XCTAssertEqual((first.error as? URLError)?.code, .cancelled)

        // The stream that was already running still receives data.
        StreamProtocol.sendChunk(to: url("second"))
        wait(for: [second.receivedChunk(2)], timeout: 5)

        // A new stream can start on the same session.
        let third = StreamDelegate()
        let thirdStream = startStream("third", delegate: third)
        wait(for: [third.receivedChunk(1)], timeout: 5)
        XCTAssertTrue(first.session === third.session)

        secondStream.invalidateAndCancel()
        thirdStream.invalidateAndCancel()
        wait(for: [second.completed, third.completed], timeout: 5)
    }

    func testCancellingBeforeTheStreamStartsCancelsItsTask() {
        let delegate = StreamDelegate()
        let stream = makeStream("early", delegate: delegate)

        stream.invalidateAndCancel()
        stream.performSession()

        wait(for: [delegate.completed], timeout: 5)
        XCTAssertEqual((delegate.error as? URLError)?.code, .cancelled)
    }

    func testCompletedStreamReleasesItsDelegate() {
        weak var releasedDelegate: StreamDelegate?
        // A caller can keep the cancellation handle after the stream ends. It must not keep the callbacks alive.
        var heldRequest: CancellableRequest?

        func runStream() {
            let delegate = StreamDelegate()
            releasedDelegate = delegate
            let stream = startStream("completed", delegate: delegate)
            heldRequest = SessionInvalidator(session: stream)
            wait(for: [delegate.receivedChunk(1)], timeout: 5)
            StreamProtocol.finish(url("completed"))
            wait(for: [delegate.completed], timeout: 5)
            XCTAssertNil(delegate.error)
            stream.invalidateAndCancel()
        }
        runStream()

        // The callback that completed the stream can still be returning on the session's queue.
        let released = XCTNSPredicateExpectation(
            predicate: NSPredicate { _, _ in releasedDelegate == nil },
            object: nil
        )
        withExtendedLifetime(heldRequest) {
            wait(for: [released], timeout: 5)
        }

        // The shared session outlives the stream.
        let next = StreamDelegate()
        let nextStream = startStream("next", delegate: next)
        wait(for: [next.receivedChunk(1)], timeout: 5)
        nextStream.invalidateAndCancel()
        wait(for: [next.completed], timeout: 5)
    }

    private func url(_ name: String) -> URL {
        URL(string: "https://example.com/\(name)")!
    }

    private func makeStream(_ name: String, delegate: StreamDelegate) -> DataTaskPerformingURLSession {
        DataTaskPerformingURLSession(
            urlRequest: URLRequest(url: url(name)),
            urlSession: factory.makeUrlSession(delegate: delegate)
        )
    }

    private func startStream(_ name: String, delegate: StreamDelegate) -> DataTaskPerformingURLSession {
        let stream = makeStream(name, delegate: delegate)
        stream.performSession()
        return stream
    }
}

/// Sends one chunk when a request starts, then keeps the response open until the test sends more, finishes or cancels it.
private final class StreamProtocol: URLProtocol {
    private static let lock = NSLock()
    nonisolated(unsafe) private static var active: [URL: StreamProtocol] = [:]

    static func sendChunk(to url: URL) {
        stream(for: url)?.sendChunk()
    }

    static func finish(_ url: URL) {
        stream(for: url).map { $0.client?.urlProtocolDidFinishLoading($0) }
    }

    private static func stream(for url: URL) -> StreamProtocol? {
        lock.lock()
        defer { lock.unlock() }
        return active[url]
    }

    private static func setStream(_ stream: StreamProtocol?, for url: URL) {
        lock.lock()
        defer { lock.unlock() }
        active[url] = stream
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let url = request.url!
        Self.setStream(self, for: url)
        let response = URLResponse(url: url, mimeType: "text/event-stream", expectedContentLength: -1, textEncodingName: nil)
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        sendChunk()
    }

    override func stopLoading() {
        Self.setStream(nil, for: request.url!)
    }

    private func sendChunk() {
        client?.urlProtocol(self, didLoad: Data("chunk".utf8))
    }
}

private final class StreamDelegate: URLSessionDataDelegateProtocol, @unchecked Sendable {
    let completed = XCTestExpectation(description: "Stream completed")
    private let chunks = (1...2).map { XCTestExpectation(description: "Received chunk \($0)") }
    private var receivedChunkCount = 0
    private(set) var session: URLSession?
    private(set) var error: Error?

    func receivedChunk(_ number: Int) -> XCTestExpectation {
        chunks[number - 1]
    }

    func urlSession(_ session: URLSessionProtocol, dataTask: URLSessionDataTaskProtocol, didReceive data: Data) {
        self.session = session as? URLSession
        if receivedChunkCount < chunks.count {
            chunks[receivedChunkCount].fulfill()
        }
        receivedChunkCount += 1
    }

    func urlSession(_ session: URLSessionProtocol, task: URLSessionTaskProtocol, didCompleteWithError error: Error?) {
        self.error = error
        completed.fulfill()
    }

    func urlSession(_ session: URLSessionProtocol, dataTask: URLSessionDataTaskProtocol, didReceive response: URLResponse, completionHandler: @escaping @Sendable (URLSession.ResponseDisposition) -> Void) {
        completionHandler(.allow)
    }

    func urlSession(_ session: URLSession, didReceive challenge: URLAuthenticationChallenge, completionHandler: @escaping @Sendable (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        completionHandler(.performDefaultHandling, nil)
    }
}
#endif
