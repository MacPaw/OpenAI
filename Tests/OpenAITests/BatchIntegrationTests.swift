//
//  BatchIntegrationTests.swift
//  OpenAI
//

import XCTest
@testable import OpenAI

/// Runs a small batch against the live API. Skipped unless `OPENAI_API_KEY` is set; a batch usually finishes within
/// minutes but may take longer, so the test can be slow.
class BatchIntegrationTests: XCTestCase {

    private var openAI: OpenAI!

    override func setUp() async throws {
        guard let apiKey = ProcessInfo.processInfo.environment["OPENAI_API_KEY"], !apiKey.isEmpty else {
            throw XCTSkip("OPENAI_API_KEY is not set")
        }
        openAI = OpenAI(configuration: .init(token: apiKey))
    }

    func testSubmitAndWait() async throws {
        let questions = ["request-1": "What is 2+2? Reply with just the number.",
                         "request-2": "What is the capital of France? Reply with just the city name."]
        let requests = questions.sorted { $0.key < $1.key }.map { customId, question in
            BatchRequestLine(
                customId: customId,
                url: .chatCompletions,
                body: ChatQuery(messages: [.user(.init(content: .string(question)))], model: .gpt4_o_mini)
            )
        }

        let batch = try await openAI.submitBatch(requests, endpoint: .chatCompletions, fileName: "integration-test.jsonl")

        let output: BatchOutput
        do {
            output = try await openAI.waitForBatch(id: batch.id, pollingInterval: 15, timeout: 30 * 60)
        } catch BatchWaitError.timedOut(let lastBatch) {
            _ = try await openAI.batches.cancel(id: batch.id)
            XCTFail("Batch \(batch.id) didn't finish in 30 minutes; last status \(lastBatch.status.rawValue). It was cancelled.")
            return
        }

        XCTAssertEqual(output.batch.status, .completed)
        XCTAssertEqual(output.errorLines, [])
        XCTAssertEqual(Set(output.outputLines.map(\.customId)), Set(questions.keys))
        for line in output.outputLines {
            let response = try XCTUnwrap(line.response, "No response for \(line.customId)")
            XCTAssertEqual(response.statusCode, 200)
            let result = try response.decodeBody(as: ChatResult.self)
            XCTAssertNotNil(result.choices.first?.message.content)
        }
    }
}
