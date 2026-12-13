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
}
