import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import XCTest
@testable import OpenAI

final class DataTaskPerformingURLSessionTests: XCTestCase {
    private final class RecordingURLSession: URLSessionMock, @unchecked Sendable {
        var cancelCountAtFinish: Int?

        override func finishTasksAndInvalidate() {
            cancelCountAtFinish = dataTask.cancelCallCount
            super.finishTasksAndInvalidate()
        }
    }

    func testCancelStopsDataTaskBeforeFinishingSession() {
        let urlSession = RecordingURLSession()
        let dataTask = DataTaskMock()
        urlSession.dataTask = dataTask
        let request = URLRequest(url: URL(string: "https://example.com/")!)
        let session = DataTaskPerformingURLSession(urlRequest: request, urlSession: urlSession)

        session.performSession()
        session.invalidateAndCancel()

        XCTAssertEqual(dataTask.cancelCallCount, 1)
        XCTAssertEqual(urlSession.cancelCountAtFinish, 1)
        XCTAssertEqual(urlSession.finishTasksAndInvalidateCallCount, 1)
        XCTAssertEqual(urlSession.invalidateAndCancelCallCount, 0)
    }

    #if canImport(FoundationNetworking)
    func testCancellingActiveStreamKeepsSessionAvailableForOtherStreams() throws {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StreamProtocol.self]
        let factory = FoundationURLSessionFactory(configuration: configuration)
        let first = StreamDelegate()
        let second = StreamDelegate()
        let request = URLRequest(url: URL(string: "https://example.com/stream")!)
        let stream = factory.makeSession(for: request, delegate: first)
        let other = factory.makeSession(for: request, delegate: second)

        stream.performSession()
        other.performSession()
        wait(for: [first.received, second.received], timeout: 5)
        let session = try XCTUnwrap(first.session)
        XCTAssertTrue(session === second.session)

        stream.invalidateAndCancel()
        wait(for: [first.completed], timeout: 5)
        XCTAssertEqual((first.error as? URLError)?.code, .cancelled)

        let third = StreamDelegate()
        let next = factory.makeSession(for: request, delegate: third)
        next.performSession()
        wait(for: [third.received], timeout: 5)
        XCTAssertTrue(session === third.session)
        other.invalidateAndCancel()
        next.invalidateAndCancel()
        wait(for: [second.completed, third.completed], timeout: 5)
    }

    private final class StreamProtocol: URLProtocol {
        override class func canInit(with request: URLRequest) -> Bool { true }
        override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

        override func startLoading() {
            let response = URLResponse(url: request.url!, mimeType: "text/event-stream", expectedContentLength: -1, textEncodingName: nil)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: Data("chunk".utf8))
            // Leave the stream open until the consumer cancels it.
        }

        override func stopLoading() {}
    }

    private final class StreamDelegate: URLSessionDataDelegateProtocol, @unchecked Sendable {
        let received = XCTestExpectation(description: "Received stream data")
        let completed = XCTestExpectation(description: "Stream completed")
        var session: URLSession?
        var error: Error?

        func urlSession(_ session: URLSessionProtocol, dataTask: URLSessionDataTaskProtocol, didReceive data: Data) {
            self.session = session as? URLSession
            received.fulfill()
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
}
