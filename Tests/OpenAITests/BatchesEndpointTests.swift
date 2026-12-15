//
//  BatchesEndpointTests.swift
//  OpenAI
//

import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import OpenAI

class BatchesEndpointTests: XCTestCase {

    private var openAI: OpenAIProtocol!
    private let urlSession = URLSessionMock()

    override func setUp() async throws {
        let configuration = OpenAI.Configuration(token: "foo", organizationIdentifier: "bar", timeoutInterval: 14)
        self.openAI = OpenAI(configuration: configuration, session: self.urlSession, streamingSessionFactory: MockStreamingSessionFactory())
    }

    // MARK: - Create

    func testCreate() async throws {
        let expectedResult = Components.Schemas.Batch.mock()
        urlSession.dataTask = try DataTaskMock.successfulJson(with: expectedResult)

        let query = Components.Schemas.CreateBatchRequest(
            inputFileId: "file-abc123",
            endpoint: .chatCompletions,
            completionWindow: .twentyFourHours,
            metadata: .init(additionalProperties: ["project": "eval"]),
            outputExpiresAfter: .init(anchor: .createdAt, seconds: 3600)
        )
        let result = try await openAI.batches.create(query: query)
        XCTAssertEqual(result, expectedResult)

        let request = try XCTUnwrap(urlSession.dataAsyncCalls.last?.request)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/v1/batches")
        let body = try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(request.httpBody)) as? [String: Any])
        XCTAssertEqual(body["input_file_id"] as? String, "file-abc123")
        XCTAssertEqual(body["endpoint"] as? String, "/v1/chat/completions")
        XCTAssertEqual(body["completion_window"] as? String, "24h")
        XCTAssertEqual(body["metadata"] as? [String: String], ["project": "eval"])
        let expiration = try XCTUnwrap(body["output_expires_after"] as? [String: Any])
        XCTAssertEqual(expiration["anchor"] as? String, "created_at")
        XCTAssertEqual(expiration["seconds"] as? Int, 3600)
    }

    func testEndpointAliases() {
        let aliases: [Components.Schemas.CreateBatchRequest.EndpointPayload] = [
            .responses, .chatCompletions, .embeddings, .completions,
            .moderations, .imagesGenerations, .imagesEdits,
        ]
        XCTAssertEqual(aliases.map(\.rawValue), [
            "/v1/responses", "/v1/chat/completions", "/v1/embeddings", "/v1/completions",
            "/v1/moderations", "/v1/images/generations", "/v1/images/edits",
        ])
        // Every case has an alias except `/v1/videos`, which batch creation no longer accepts.
        XCTAssertEqual(Set(aliases + [._sol_v1Videos]), Set(Components.Schemas.CreateBatchRequest.EndpointPayload.allCases))
        XCTAssertEqual(Components.Schemas.CreateBatchRequest.CompletionWindowPayload.twentyFourHours.rawValue, "24h")
    }

    // MARK: - Retrieve

    func testRetrieve() async throws {
        let expectedResult = Components.Schemas.Batch.mock(status: .completed, outputFileId: "file-output")
        urlSession.dataTask = try DataTaskMock.successfulJson(with: expectedResult)

        let result = try await openAI.batches.retrieve(id: "batch_abc123")
        XCTAssertEqual(result, expectedResult)

        let request = try XCTUnwrap(urlSession.dataAsyncCalls.last?.request)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/v1/batches/batch_abc123")
    }

    // MARK: - List

    func testList() async throws {
        let expectedResult = Components.Schemas.ListBatchesResponse(
            data: [.mock(id: "batch_abc123"), .mock(id: "batch_def456")],
            firstId: "batch_abc123",
            lastId: "batch_def456",
            hasMore: false,
            object: .list
        )
        urlSession.dataTask = try DataTaskMock.successfulJson(with: expectedResult)

        let result = try await openAI.batches.list()
        XCTAssertEqual(result, expectedResult)

        let request = try XCTUnwrap(urlSession.dataAsyncCalls.last?.request)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/v1/batches")
        XCTAssertNil(request.url?.query)
    }

    func testListWithQuery() async throws {
        urlSession.dataTask = try DataTaskMock.successfulJson(with: Components.Schemas.ListBatchesResponse(
            data: [.mock(id: "batch_ghi789")],
            firstId: "batch_ghi789",
            lastId: "batch_ghi789",
            hasMore: true,
            object: .list
        ))

        _ = try await openAI.batches.list(query: .init(after: "batch_def456", limit: 1))

        let url = try XCTUnwrap(urlSession.dataAsyncCalls.last?.request.url)
        let queryItems = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems
        XCTAssertEqual(queryItems, [
            .init(name: "after", value: "batch_def456"),
            .init(name: "limit", value: "1"),
        ])
    }

    /// An empty page returns `null` IDs, as the Files API does.
    func testListDecodesEmptyPage() async throws {
        urlSession.dataTask = DataTaskMock.successful(with: Data("""
        {"object": "list", "data": [], "first_id": null, "last_id": null, "has_more": false}
        """.utf8))

        let result = try await openAI.batches.list()
        XCTAssertEqual(result.data, [])
        XCTAssertNil(result.firstId)
        XCTAssertNil(result.lastId)
    }

    // MARK: - Cancel

    func testCancel() async throws {
        let expectedResult = Components.Schemas.Batch.mock(status: .cancelling)
        urlSession.dataTask = try DataTaskMock.successfulJson(with: expectedResult)

        let result = try await openAI.batches.cancel(id: "batch_abc123")
        XCTAssertEqual(result, expectedResult)

        let request = try XCTUnwrap(urlSession.dataAsyncCalls.last?.request)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/v1/batches/batch_abc123/cancel")
        XCTAssertNil(request.httpBody)
    }

    func testCancelWithCompletionHandler() throws {
        let expectedResult = Components.Schemas.Batch.mock(status: .cancelling)
        urlSession.dataTask = try DataTaskMock.successfulJson(with: expectedResult)

        let expectation = expectation(description: "cancel completes")
        let result = UncheckedBox<Result<Components.Schemas.Batch, Error>>()
        openAI.batches.cancel(id: "batch_abc123") {
            result.value = $0
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 1)

        XCTAssertEqual(try result.value?.get(), expectedResult)
        XCTAssertEqual(urlSession.dataTaskWithCompletionCalls.last?.request.url?.path, "/v1/batches/batch_abc123/cancel")
    }

    // MARK: - Decoding

    /// The batch object example from the API reference, including the fields the generated type adds over the
    /// original hand-written one: `model`, `errors` and `usage`.
    func testBatchDecodesAPIReferenceExample() throws {
        let json = """
        {
          "id": "batch_abc123",
          "object": "batch",
          "endpoint": "/v1/chat/completions",
          "model": "gpt-4o-mini",
          "errors": {
            "object": "list",
            "data": [{ "code": "invalid_json", "message": "Invalid JSON", "param": null, "line": 3 }]
          },
          "input_file_id": "file-abc123",
          "completion_window": "24h",
          "status": "completed",
          "output_file_id": "file-cvaTdG",
          "error_file_id": "file-HOWS94",
          "created_at": 1711471533,
          "in_progress_at": 1711471538,
          "expires_at": 1711557933,
          "finalizing_at": 1711493133,
          "completed_at": 1711493163,
          "failed_at": null,
          "expired_at": null,
          "cancelling_at": null,
          "cancelled_at": null,
          "request_counts": { "total": 100, "completed": 95, "failed": 5 },
          "usage": {
            "input_tokens": 1500,
            "input_tokens_details": { "cached_tokens": 1024 },
            "output_tokens": 500,
            "output_tokens_details": { "reasoning_tokens": 300 },
            "total_tokens": 2000
          },
          "metadata": { "customer_id": "user_123456789" }
        }
        """

        let batch = try JSONDecoder().decode(Components.Schemas.Batch.self, from: Data(json.utf8))
        XCTAssertEqual(batch.status, .completed)
        XCTAssertEqual(batch.model, "gpt-4o-mini")
        XCTAssertEqual(batch.errors?.data?.first?.line, 3)
        XCTAssertEqual(batch.usage?.inputTokensDetails.cachedTokens, 1024)
        XCTAssertEqual(batch.requestCounts?.failed, 5)
        XCTAssertNil(batch.failedAt)
        XCTAssertEqual(batch.metadata?.additionalProperties["customer_id"], "user_123456789")
    }

#if canImport(Combine)
    @MainActor
    func testRetrieveWithCombine() throws {
        let urlSession = URLSessionMockCombine()
        let openAI = OpenAI(
            configuration: .init(token: "foo", organizationIdentifier: "bar", timeoutInterval: 14),
            session: urlSession,
            streamingSessionFactory: MockStreamingSessionFactory()
        )
        let expectedResult = Components.Schemas.Batch.mock()
        urlSession.dataTask = try DataTaskMock.successfulJson(with: expectedResult)

        let result = try awaitPublisher(openAI.batches.retrieve(id: "batch_abc123"))
        XCTAssertEqual(result, expectedResult)
        XCTAssertEqual(urlSession.dataTaskPublisherCalls.last?.request.url?.path, "/v1/batches/batch_abc123")
    }
#endif
}

extension Components.Schemas.Batch {
    static func mock(
        id: String = "batch_abc123",
        status: StatusPayload = .validating,
        outputFileId: String? = nil,
        errorFileId: String? = nil,
        errors: ErrorsPayload? = nil
    ) -> Self {
        .init(
            id: id,
            object: .batch,
            endpoint: "/v1/chat/completions",
            errors: errors,
            inputFileId: "file-abc123",
            completionWindow: "24h",
            status: status,
            outputFileId: outputFileId,
            errorFileId: errorFileId,
            createdAt: 1714508499
        )
    }
}
