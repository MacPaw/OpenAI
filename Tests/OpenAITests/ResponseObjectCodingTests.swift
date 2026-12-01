//
//  ResponseObjectCodingTests.swift
//  OpenAI
//

// Swift Testing ships with Swift 6 toolchains. The package still supports Swift 5.10, where these tests do not exist.
#if canImport(Testing)
import Testing
@testable import OpenAI
import Foundation

struct ResponseObjectCodingTests {
    private let minimalJSON = """
    {
        "id": "resp-abc123",
        "object": "response",
        "model": "gpt-4o",
        "created_at": 1717459200,
        "output": [],
        "tools": [],
        "tool_choice": "auto",
        "metadata": {},
        "parallel_tool_calls": false
    }
    """

    @Test func decodeMinimalResponse() throws {
        let response = try decode(minimalJSON)
        #expect(response.id == "resp-abc123")
        #expect(response.object == "response")
        #expect(response.model == "gpt-4o")
        #expect(response.output.isEmpty)
        #expect(response.tools.isEmpty)
    }

    @Test func decodeCreatedAtAsDouble() throws {
        let response = try decode(minimalJSON)
        #expect(response.createdAt == 1717459200.0)
    }

    @Test func decodeIncompleteDetailsAbsent() throws {
        let response = try decode(minimalJSON)
        #expect(response.incompleteDetails == nil)
    }

    @Test func decodeIncompleteDetailsNull() throws {
        let json = """
        {
            "id": "resp-abc123",
            "object": "response",
            "model": "gpt-4o",
            "created_at": 1717459200,
            "output": [],
            "tools": [],
            "tool_choice": "auto",
            "metadata": {},
            "parallel_tool_calls": false,
            "incomplete_details": null
        }
        """
        let response = try decode(json)
        #expect(response.incompleteDetails == nil)
    }

    @Test func decodeIncompleteDetailsPresent() throws {
        let json = """
        {
            "id": "resp-abc123",
            "object": "response",
            "model": "gpt-4o",
            "created_at": 1717459200,
            "output": [],
            "tools": [],
            "tool_choice": "auto",
            "metadata": {},
            "parallel_tool_calls": false,
            "incomplete_details": { "reason": "max_output_tokens" }
        }
        """
        let response = try decode(json)
        #expect(response.incompleteDetails != nil)
    }

    /// A compatible provider that reports only `cached_tokens` must not drop the response when parsing is relaxed.
    @Test func decodeUsageWhenCacheWriteTokensOmittedWithRelaxed() throws {
        let response = try decode(usageJSON(inputTokenDetails: #"{ "cached_tokens": 12 }"#), options: .relaxed)
        #expect(response.usage?.inputTokens == 20)
        #expect(response.usage?.outputTokens == 5)
        #expect(response.usage?.totalTokens == 25)
        #expect(response.usage?.inputTokensDetails.cachedTokens == 12)
        #expect(response.usage?.inputTokensDetails.cacheWriteTokens == 0)
        #expect(response.usage?.outputTokensDetails.reasoningTokens == 0)
        #expect(outputText(response) == "hello")
    }

    @Test func decodeUsageWhenCacheWriteTokensIsNullWithRelaxed() throws {
        let response = try decode(usageJSON(inputTokenDetails: #"{ "cached_tokens": 4, "cache_write_tokens": null }"#), options: .relaxed)
        #expect(response.usage?.inputTokensDetails.cachedTokens == 4)
        #expect(response.usage?.inputTokensDetails.cacheWriteTokens == 0)
        #expect(outputText(response) == "hello")
    }

    @Test func decodeUsageWhenCacheWriteTokensOmittedWithoutOptionsThrows() {
        #expect(throws: DecodingError.self) {
            try decode(usageJSON(inputTokenDetails: #"{ "cached_tokens": 12 }"#))
        }
    }

    @Test func decodeUsageKeepsPresentCacheWriteTokens() throws {
        let response = try decode(usageJSON(inputTokenDetails: #"{ "cached_tokens": 12, "cache_write_tokens": 7 }"#), options: .relaxed)
        #expect(response.usage?.inputTokensDetails.cachedTokens == 12)
        #expect(response.usage?.inputTokensDetails.cacheWriteTokens == 7)
        #expect(outputText(response) == "hello")
    }

    private func usageJSON(inputTokenDetails: String) -> String {
        """
        {
            "id": "resp-abc123",
            "object": "response",
            "model": "gpt-4o",
            "created_at": 1717459200,
            "output": [{
                "id": "msg_1",
                "type": "message",
                "role": "assistant",
                "status": "completed",
                "content": [{
                    "type": "output_text",
                    "text": "hello",
                    "annotations": [],
                    "logprobs": []
                }]
            }],
            "tools": [],
            "tool_choice": "auto",
            "metadata": {},
            "parallel_tool_calls": false,
            "usage": {
                "input_tokens": 20,
                "output_tokens": 5,
                "total_tokens": 25,
                "input_tokens_details": \(inputTokenDetails),
                "output_tokens_details": { "reasoning_tokens": 0 }
            }
        }
        """
    }

    private func outputText(_ response: ResponseObject) -> String? {
        guard case .outputMessage(let message) = response.output.first,
              case .outputTextContent(let text) = message.content.first else {
            return nil
        }
        return text.text
    }

    private func decode(_ json: String, options: ParsingOptions = []) throws -> ResponseObject {
        let decoder = JSONDecoder()
        decoder.userInfo[.parsingOptions] = options
        return try decoder.decode(ResponseObject.self, from: Data(json.utf8))
    }
}
#endif
