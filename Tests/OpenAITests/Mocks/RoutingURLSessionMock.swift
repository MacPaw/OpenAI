//
//  RoutingURLSessionMock.swift
//  OpenAI
//

import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import OpenAI

/// Serves queued responses by request method and path, for tests whose code makes several different async requests.
/// A request with no queued response throws ``UnexpectedRequest``.
final class RoutingURLSessionMock: URLSessionMock, @unchecked Sendable {
    struct UnexpectedRequest: Error {
        let route: String
    }

    private var responses: [String: [(statusCode: Int, data: Data)]] = [:]

    func enqueue(_ method: String, _ path: String, statusCode: Int = 200, data: Data) {
        responses["\(method) \(path)", default: []].append((statusCode, data))
    }

    func enqueue(_ method: String, _ path: String, json value: Encodable) throws {
        enqueue(method, path, data: try JSONEncoder().encode(value))
    }

    /// The method and path of every async request, in order.
    var routes: [String] {
        dataAsyncCalls.map { "\($0.request.httpMethod ?? "") \($0.request.url?.path ?? "")" }
    }

    override func data(for request: URLRequest, delegate: (any URLSessionTaskDelegate)?) async throws -> (Data, URLResponse) {
        dataAsyncCalls.append(.init(request: request, delegate: delegate))
        let route = "\(request.httpMethod ?? "") \(request.url?.path ?? "")"
        guard let response = responses[route]?.first else {
            throw UnexpectedRequest(route: route)
        }
        responses[route]?.removeFirst()
        let url = request.url ?? URL(fileURLWithPath: "")
        return (response.data, HTTPURLResponse(url: url, statusCode: response.statusCode, httpVersion: nil, headerFields: nil)!)
    }
}
