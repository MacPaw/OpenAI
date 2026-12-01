//
//  BatchConvenienceTests.swift
//  OpenAI
//

import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import OpenAI

class BatchConvenienceTests: XCTestCase {

    private let urlSession = RoutingURLSessionMock()

    private func makeOpenAI(parsingOptions: ParsingOptions = []) -> OpenAI {
        OpenAI(
            configuration: .init(token: "foo", timeoutInterval: 14, parsingOptions: parsingOptions),
            session: urlSession,
            streamingSessionFactory: MockStreamingSessionFactory()
        )
    }

    // MARK: - Lines

    func testResponseLinesDecodeSuccessAndFailure() throws {
        let data = Data((Self.chatOutputLine + "\n" + Self.failedLine + "\n\n").utf8)

        let lines = try BatchResponseLine.decodeLines(from: data, parsingOptions: [])

        XCTAssertEqual(lines.map(\.customId), ["request-1", "request-2"])
        let response = try XCTUnwrap(lines[0].response)
        XCTAssertEqual(response.statusCode, 200)
        XCTAssertEqual(response.requestId, "req_1")
        XCTAssertNil(lines[0].error)
        let result = try response.decodeBody(as: ChatResult.self)
        XCTAssertEqual(result.choices.first?.message.content, "Hello, world!")

        XCTAssertNil(lines[1].response)
        XCTAssertEqual(lines[1].error, .init(code: "batch_expired", message: "This request could not be executed before the completion window expired."))
    }

    func testDecodeBodyUsesTheLinesParsingOptions() throws {
        let strict = try XCTUnwrap(BatchResponseLine.decodeLines(from: Data(Self.chatLineWithoutObject.utf8), parsingOptions: []).first?.response)
        XCTAssertThrowsError(try strict.decodeBody(as: ChatResult.self))

        let relaxed = try XCTUnwrap(BatchResponseLine.decodeLines(from: Data(Self.chatLineWithoutObject.utf8), parsingOptions: .relaxed).first?.response)
        XCTAssertEqual(try relaxed.decodeBody(as: ChatResult.self).object, "")
    }

    func testDecodeBodyThrowsAPIErrorForErrorBody() throws {
        let line = """
        {"id": "batch_req_2", "custom_id": "request-2", "response": {"status_code": 400, "request_id": "req_2", "body": \
        {"error": {"message": "Invalid model", "type": "invalid_request_error", "param": "model", "code": null}}}, "error": null}
        """
        let response = try XCTUnwrap(BatchResponseLine.decodeLines(from: Data(line.utf8), parsingOptions: []).first?.response)

        XCTAssertThrowsError(try response.decodeBody(as: ChatResult.self)) { error in
            XCTAssertEqual((error as? APIErrorResponse)?.error.message, "Invalid model")
        }
    }

    /// The body comes from JSONL text, so this covers how a decoded line classifies booleans, fractions and `null`.
    func testDecodeBodyDecodesADecodableOnlyType() throws {
        struct Job: Decodable { let id: String; let finished: Bool; let score: Decimal; let note: String? }
        let line = """
        {"id": "batch_req_1", "custom_id": "request-1", "response": {"status_code": 200, "request_id": "req_1", "body": \
        {"id": "job_1", "finished": true, "score": 0.75, "note": null}}, "error": null}
        """
        let response = try XCTUnwrap(BatchResponseLine.decodeLines(from: Data(line.utf8), parsingOptions: []).first?.response)

        let job = try response.decodeBody(as: Job.self)
        XCTAssertEqual(job.id, "job_1")
        XCTAssertTrue(job.finished)
        XCTAssertEqual(job.score, Decimal(string: "0.75"))
        XCTAssertNil(job.note)
    }

    func testLineWithoutIdDecodes() throws {
        let line = """
        {"custom_id": "task-0", "response": {"body": {"id": "chatcmpl-123"}, "request_id": "req_1", "status_code": 200}, "error": null}
        """

        let decoded = try XCTUnwrap(BatchResponseLine.decodeLines(from: Data(line.utf8), parsingOptions: []).first)

        XCTAssertNil(decoded.id)
        XCTAssertEqual(decoded.customId, "task-0")
        XCTAssertEqual(decoded.response?.requestId, "req_1")
    }

    func testLineEnvelopeUsesParsingOptions() throws {
        // `request_id` is missing; only `.fillRequiredFieldIfKeyNotFound` accepts that.
        let line = """
        {"id": "batch_req_1", "custom_id": "request-1", "response": {"status_code": 200, "body": {}}, "error": null}
        """

        XCTAssertThrowsError(try BatchResponseLine.decodeLines(from: Data(line.utf8), parsingOptions: []))
        let relaxed = try XCTUnwrap(BatchResponseLine.decodeLines(from: Data(line.utf8), parsingOptions: .relaxed).first)
        XCTAssertEqual(relaxed.response?.requestId, "")
        XCTAssertEqual(relaxed.response?.statusCode, 200)
    }

    func testLineCustomIdUsesParsingOptions() throws {
        // `custom_id` is missing. A missing key rather than `null`, because on Linux with Swift 5.10, Foundation reports
        // a `null` string as a type mismatch, which `ParsingOptions` doesn't cover.
        let line = #"{"id": "batch_req_1", "response": null, "error": {"code": "x", "message": "y"}}"#

        XCTAssertThrowsError(try BatchResponseLine.decodeLines(from: Data(line.utf8), parsingOptions: []))
        let relaxed = try XCTUnwrap(BatchResponseLine.decodeLines(from: Data(line.utf8), parsingOptions: .relaxed).first)
        XCTAssertEqual(relaxed.customId, "")
    }

    /// Bodies built with the public initializers can nest typed collections, not only `AnyJSONDocument`.
    func testDecodeBodyHandlesTypedNestedCollections() throws {
        struct Page: Decodable {
            let data: [Item]
            struct Item: Decodable { let index: Int; let score: Decimal; let note: String? }
        }
        // The outer value is a `[String: [AnyJSONDocument]]`, so its nulls and decimals are only written correctly if
        // typed collections are encoded element by element.
        let response = BatchResponseLine.Response(
            statusCode: 200,
            requestId: "req_1",
            body: AnyJSONDocument(["data": [
                AnyJSONDocument(["index": AnyJSONDocument(0), "score": AnyJSONDocument(Decimal(string: "0.5")!), "note": AnyJSONDocument("first")]),
                AnyJSONDocument(["index": AnyJSONDocument(1), "score": AnyJSONDocument(Decimal(string: "0.25")!), "note": AnyJSONDocument(JSONNullValue())]),
            ]])
        )

        let page = try response.decodeBody(as: Page.self)
        XCTAssertEqual(page.data.map(\.index), [0, 1])
        XCTAssertEqual(page.data.map(\.score), [Decimal(string: "0.5"), Decimal(string: "0.25")])
        XCTAssertEqual(page.data.map(\.note), ["first", nil])
    }

    func testDecodeBodyThrowsForNonFiniteNumber() {
        let response = BatchResponseLine.Response(statusCode: 200, requestId: "req_1", body: AnyJSONDocument(["score": AnyJSONDocument(Double.nan)]))

        XCTAssertThrowsError(try response.decodeBody(as: [String: Double].self)) { error in
            XCTAssertTrue(error is EncodingError, "Expected EncodingError, got \(error)")
        }
    }

    // MARK: - Submit

    func testSubmitBatchUploadsJSONLAndCreatesTheBatch() async throws {
        try urlSession.enqueue("POST", "/v1/files", json: OpenAIFile.mock(id: "file-input"))
        let expectedBatch = Components.Schemas.Batch.mock()
        try urlSession.enqueue("POST", "/v1/batches", json: expectedBatch)
        // Called through the protocol, so test doubles of `OpenAIProtocol` get it too.
        let openAI: OpenAIProtocol = makeOpenAI()

        let batch = try await openAI.submitBatch(
            [
                BatchRequestLine(customId: "request-1", url: .embeddings, body: EmbeddingsQuery(input: .string("one"), model: .textEmbeddingAda)),
                BatchRequestLine(customId: "request-2", url: .embeddings, body: EmbeddingsQuery(input: .string("two"), model: .textEmbeddingAda)),
            ],
            endpoint: .embeddings,
            fileName: "embeddings.jsonl",
            metadata: .init(additionalProperties: ["project": "eval"]),
            outputExpiresAfter: .init(anchor: .createdAt, seconds: 3600)
        )

        XCTAssertEqual(batch, expectedBatch)
        XCTAssertEqual(urlSession.routes, ["POST /v1/files", "POST /v1/batches"])

        let upload = String(decoding: try XCTUnwrap(urlSession.dataAsyncCalls[0].request.httpBody), as: UTF8.self)
        XCTAssertTrue(upload.contains("name=\"purpose\"\r\n\r\nbatch\r\n"))
        let fileHeader = "name=\"file\"; filename=\"embeddings.jsonl\"\r\nContent-Type: application/jsonl\r\n\r\n"
        let fileStart = try XCTUnwrap(upload.range(of: fileHeader)).upperBound
        let fileEnd = try XCTUnwrap(upload.range(of: "\r\n--", range: fileStart..<upload.endIndex)).lowerBound
        let jsonl = upload[fileStart..<fileEnd]
        XCTAssertTrue(jsonl.hasSuffix("\n"))
        let lines = try jsonl.split(separator: "\n").map {
            try XCTUnwrap(JSONSerialization.jsonObject(with: Data($0.utf8)) as? [String: Any])
        }
        XCTAssertEqual(lines.map { $0["custom_id"] as? String }, ["request-1", "request-2"])
        XCTAssertEqual(lines.map { $0["method"] as? String }, ["POST", "POST"])
        XCTAssertEqual(lines.map { $0["url"] as? String }, ["/v1/embeddings", "/v1/embeddings"])
        let body = try XCTUnwrap(lines[0]["body"] as? [String: Any])
        XCTAssertEqual(body["input"] as? String, "one")
        XCTAssertEqual(body["model"] as? String, "text-embedding-ada-002")

        let create = try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(urlSession.dataAsyncCalls[1].request.httpBody)) as? [String: Any])
        XCTAssertEqual(create["input_file_id"] as? String, "file-input")
        XCTAssertEqual(create["endpoint"] as? String, "/v1/embeddings")
        XCTAssertEqual(create["completion_window"] as? String, "24h")
        XCTAssertEqual(create["metadata"] as? [String: String], ["project": "eval"])
        let expiration = try XCTUnwrap(create["output_expires_after"] as? [String: Any])
        XCTAssertEqual(expiration["anchor"] as? String, "created_at")
        XCTAssertEqual(expiration["seconds"] as? Int, 3600)
    }

    // MARK: - Wait

    func testWaitPollsUntilCompletedAndDownloadsOutputAndErrorFiles() async throws {
        try urlSession.enqueue("GET", "/v1/batches/batch_abc123", json: Components.Schemas.Batch.mock(status: .validating))
        try urlSession.enqueue("GET", "/v1/batches/batch_abc123", json: Components.Schemas.Batch.mock(status: .inProgress))
        try urlSession.enqueue("GET", "/v1/batches/batch_abc123", json: Components.Schemas.Batch.mock(status: .finalizing))
        let completed = Components.Schemas.Batch.mock(status: .completed, outputFileId: "file-output", errorFileId: "file-errors")
        try urlSession.enqueue("GET", "/v1/batches/batch_abc123", json: completed)
        urlSession.enqueue("GET", "/v1/files/file-output/content", data: Data((Self.chatOutputLine + "\n").utf8))
        urlSession.enqueue("GET", "/v1/files/file-errors/content", data: Data((Self.failedLine + "\n").utf8))
        let clock = TestClock()

        let output = try await wait(makeOpenAI(), timeout: nil, clock: clock)

        XCTAssertEqual(output.batch, completed)
        XCTAssertEqual(output.outputLines.map(\.customId), ["request-1"])
        XCTAssertEqual(output.errorLines.map(\.customId), ["request-2"])
        XCTAssertEqual(clock.sleeps, [10, 10, 10])
        XCTAssertEqual(urlSession.routes.suffix(2), ["GET /v1/files/file-output/content", "GET /v1/files/file-errors/content"])
    }

    func testWaitDecodesLinesWithTheConfigurationsParsingOptions() async throws {
        try urlSession.enqueue("GET", "/v1/batches/batch_abc123", json: Components.Schemas.Batch.mock(status: .completed, outputFileId: "file-output"))
        urlSession.enqueue("GET", "/v1/files/file-output/content", data: Data(Self.chatLineWithoutObject.utf8))

        let output = try await wait(makeOpenAI(parsingOptions: .relaxed), timeout: nil, clock: TestClock())

        let response = try XCTUnwrap(output.outputLines.first?.response)
        XCTAssertEqual(try response.decodeBody(as: ChatResult.self).object, "")
    }

    func testWaitTreatsCancellingAsUnfinishedAndKeepsCancelledOutput() async throws {
        try urlSession.enqueue("GET", "/v1/batches/batch_abc123", json: Components.Schemas.Batch.mock(status: .cancelling))
        try urlSession.enqueue("GET", "/v1/batches/batch_abc123", json: Components.Schemas.Batch.mock(status: .cancelled, outputFileId: "file-output"))
        urlSession.enqueue("GET", "/v1/files/file-output/content", data: Data(Self.chatOutputLine.utf8))

        let output = try await wait(makeOpenAI(), timeout: nil, clock: TestClock())

        XCTAssertEqual(output.batch.status, .cancelled)
        XCTAssertEqual(output.outputLines.map(\.customId), ["request-1"])
        XCTAssertEqual(output.errorLines, [])
    }

    func testWaitKeepsExpiredOutput() async throws {
        let expired = Components.Schemas.Batch.mock(status: .expired, outputFileId: "file-output", errorFileId: "file-errors")
        try urlSession.enqueue("GET", "/v1/batches/batch_abc123", json: expired)
        urlSession.enqueue("GET", "/v1/files/file-output/content", data: Data(Self.chatOutputLine.utf8))
        urlSession.enqueue("GET", "/v1/files/file-errors/content", data: Data(Self.failedLine.utf8))

        let output = try await wait(makeOpenAI(), timeout: nil, clock: TestClock())

        XCTAssertEqual(output.batch.status, .expired)
        XCTAssertEqual(output.outputLines.map(\.customId), ["request-1"])
        XCTAssertEqual(output.errorLines.first?.error?.code, "batch_expired")
    }

    func testWaitWithoutFilesReturnsNoLines() async throws {
        try urlSession.enqueue("GET", "/v1/batches/batch_abc123", json: Components.Schemas.Batch.mock(status: .completed))

        let output = try await wait(makeOpenAI(), timeout: nil, clock: TestClock())

        XCTAssertEqual(output.outputLines, [])
        XCTAssertEqual(output.errorLines, [])
        XCTAssertEqual(urlSession.routes, ["GET /v1/batches/batch_abc123"])
    }

    func testWaitThrowsForFailedBatch() async throws {
        let failed = Components.Schemas.Batch.mock(
            status: .failed,
            errors: .init(object: "list", data: [.init(code: "invalid_json_line", message: "Line 1 is not valid JSON.", line: 1)])
        )
        try urlSession.enqueue("GET", "/v1/batches/batch_abc123", json: failed)

        do {
            _ = try await wait(makeOpenAI(), timeout: nil, clock: TestClock())
            XCTFail("Expected BatchWaitError.failed")
        } catch BatchWaitError.failed(let batch) {
            XCTAssertEqual(batch, failed)
            XCTAssertEqual(BatchWaitError.failed(batch).errorDescription, "Batch batch_abc123 failed. Line 1 is not valid JSON.")
        }
        XCTAssertEqual(urlSession.routes, ["GET /v1/batches/batch_abc123"])
    }

    func testWaitTimesOutWithoutOvershootingTheTimeout() async throws {
        for _ in 0..<4 {
            try urlSession.enqueue("GET", "/v1/batches/batch_abc123", json: Components.Schemas.Batch.mock(status: .inProgress))
        }
        let clock = TestClock()

        do {
            _ = try await wait(makeOpenAI(), timeout: 25, clock: clock)
            XCTFail("Expected BatchWaitError.timedOut")
        } catch BatchWaitError.timedOut(let batch) {
            XCTAssertEqual(batch.status, .inProgress)
        }
        // The last sleep is cut to the 5 seconds left, and the status is checked once more at the deadline.
        XCTAssertEqual(clock.sleeps, [10, 10, 5])
        XCTAssertEqual(urlSession.routes.count, 4)
    }

    // MARK: - Helpers

    private func wait(_ openAI: OpenAI, timeout: TimeInterval?, clock: TestClock) async throws -> BatchOutput {
        try await openAI.waitForBatch(
            id: "batch_abc123",
            pollingInterval: 10,
            timeout: timeout,
            now: { clock.now },
            sleep: { clock.sleep($0) }
        )
    }

    /// A clock that advances only when `waitForBatch` sleeps, and records each sleep.
    private final class TestClock: @unchecked Sendable {
        private(set) var now = Date(timeIntervalSince1970: 0)
        private(set) var sleeps: [TimeInterval] = []

        func sleep(_ seconds: TimeInterval) {
            sleeps.append(seconds)
            now = now.addingTimeInterval(seconds)
        }
    }

    /// The body has `null`s and nested objects, as real output does.
    static let chatOutputLine = """
    {"id": "batch_req_1", "custom_id": "request-1", "response": {"status_code": 200, "request_id": "req_1", "body": \
    {"id": "chatcmpl-123", "object": "chat.completion", "created": 1677652288, "model": "gpt-4", \
    "choices": [{"index": 0, "logprobs": null, "finish_reason": "stop", \
    "message": {"role": "assistant", "content": "Hello, world!", "refusal": null, "annotations": []}}], \
    "usage": {"prompt_tokens": 9, "completion_tokens": 12, "total_tokens": 21}, "system_fingerprint": null, \
    "temperature": 0.7, "store": false}}, "error": null}
    """

    /// `object` is missing from the body; `ChatResult` only accepts that with `.fillRequiredFieldIfKeyNotFound`.
    static let chatLineWithoutObject = """
    {"id": "batch_req_1", "custom_id": "request-1", "response": {"status_code": 200, "request_id": "req_1", "body": \
    {"id": "chatcmpl-123", "created": 1677652288, "model": "gpt-4", "choices": []}}, "error": null}
    """

    static let failedLine = """
    {"id": "batch_req_2", "custom_id": "request-2", "response": null, "error": \
    {"code": "batch_expired", "message": "This request could not be executed before the completion window expired."}}
    """
}
