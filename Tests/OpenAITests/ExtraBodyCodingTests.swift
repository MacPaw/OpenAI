//
//  ExtraBodyCodingTests.swift
//  OpenAI
//

import Foundation
import XCTest
@testable import OpenAI

final class ExtraBodyCodingTests: XCTestCase {
    // MARK: - ChatQuery

    func testChatQueryEncodesExtraBodyAsTopLevelFields() throws {
        let query = ChatQuery(
            messages: [.user(.init(content: .string("Hi")))],
            model: "qwen3",
            extraBody: [
                "chat_template_kwargs": AnyJSONDocument(["enable_thinking": false]),
                "top_k": AnyJSONDocument(40)
            ]
        )

        let expected = """
        {
            "model": "qwen3",
            "messages": [{"role": "user", "content": "Hi"}],
            "stream": false,
            "chat_template_kwargs": {"enable_thinking": false},
            "top_k": 40
        }
        """
        XCTAssertEqual(try encoded(query), try jsonDictionary(Data(expected.utf8)))
    }

    func testChatQueryExtraBodyReplacesStandardFields() throws {
        let query = ChatQuery(
            messages: [],
            model: .gpt4_o,
            temperature: 0.5,
            extraBody: ["temperature": AnyJSONDocument(1)]
        )

        XCTAssertEqual(try encoded(query)["temperature"] as? Int, 1)
    }

    @available(*, deprecated)
    func testChatQueryEncodesDeprecatedMaxTokens() throws {
        var query = ChatQuery(messages: [], model: .gpt4_o)
        query.maxTokens = 42

        XCTAssertEqual(try encoded(query)["max_tokens"] as? Int, 42)
    }

    /// `ChatQuery.encode(to:)` is hand-written, so a property added to the type but not to it would silently not be sent.
    @available(*, deprecated)
    func testChatQueryEncodesEveryProperty() throws {
        var query = ChatQuery(
            messages: [.user(.init(content: .string("Hi")))],
            model: .gpt4_o,
            modalities: [.text, .audio],
            audioOptions: .init(format: .pcm16, voice: .alloy),
            reasoningEffort: .low,
            frequencyPenalty: 0.1,
            logitBias: ["1": 1],
            logprobs: true,
            maxCompletionTokens: 10,
            metadata: ["key": "value"],
            n: 1,
            parallelToolCalls: true,
            prediction: .staticContent(.init(content: .textContent("text_content"))),
            presencePenalty: 0.1,
            responseFormat: .jsonObject,
            seed: 1,
            serviceTier: .flexTier,
            stop: .init(string: "stop"),
            store: true,
            temperature: 0.5,
            toolChoice: .function("get_current_weather"),
            tools: [.makeWeatherMock()],
            topLogprobs: 1,
            topP: 0.5,
            user: "user",
            webSearchOptions: .init(userLocation: nil, searchContextSize: .medium),
            stream: true,
            streamOptions: .init(includeUsage: true)
        )
        query.maxTokens = 10

        try assertEncodesEveryProperty(query)
    }

    // MARK: - CreateModelResponseQuery

    func testResponseQueryEncodesExtraBodyAsTopLevelFields() throws {
        let query = CreateModelResponseQuery(
            input: .textInput("Hi"),
            model: "qwen3",
            extraBody: [
                "chat_template_kwargs": AnyJSONDocument(["enable_thinking": false]),
                "top_k": AnyJSONDocument(40)
            ]
        )

        let expected: NSDictionary = [
            "input": "Hi",
            "model": "qwen3",
            "chat_template_kwargs": ["enable_thinking": false],
            "top_k": 40
        ]
        XCTAssertEqual(try encoded(query), expected)
    }

    func testResponseQueryExtraBodyReplacesStandardFields() throws {
        let query = CreateModelResponseQuery(
            input: .textInput("Hi"),
            model: .gpt4_o,
            temperature: 0.5,
            extraBody: ["temperature": AnyJSONDocument(1)]
        )

        XCTAssertEqual(try encoded(query)["temperature"] as? Int, 1)
    }

    func testResponseQueryDecodingLeavesExtraBodyNil() throws {
        let data = Data(#"{"input": "Hi", "model": "qwen3", "top_k": 40}"#.utf8)
        let query = try JSONDecoder().decode(CreateModelResponseQuery.self, from: data)
        XCTAssertNil(query.extraBody)
        XCTAssertEqual(query.model, "qwen3")
    }

    /// `CreateModelResponseQuery.encode(to:)` is hand-written, so a property added to the type but not to it would silently not be sent.
    func testResponseQueryEncodesEveryProperty() throws {
        let query = CreateModelResponseQuery(
            input: .textInput("Hi"),
            model: .gpt4_o,
            include: [.fileSearchCall_results],
            background: true,
            contextManagement: [.init(_type: "compaction", compactThreshold: 1000)],
            instructions: "Be concise.",
            maxOutputTokens: 10,
            metadata: .init(additionalProperties: ["key": "value"]),
            parallelToolCalls: true,
            previousResponseId: "resp_1",
            prompt: .init(id: "pmpt_abc123"),
            promptCacheKey: "user-1234",
            reasoning: .init(effort: .low),
            serviceTier: .flexTier,
            store: true,
            stream: false,
            temperature: 0.5,
            text: .init(format: .text, verbosity: .low),
            toolChoice: .ToolChoiceOptions(.auto),
            tools: [.functionTool(FunctionTool(
                type: "function",
                name: "my_function",
                description: "A test function",
                parameters: JSONSchema(fields: [.type(.object)]),
                strict: true
            ))],
            topP: 0.5,
            truncation: "auto",
            user: "user"
        )

        try assertEncodesEveryProperty(query)
    }

    // MARK: - Helpers

    /// Checks that `query` encodes one field for each of its stored properties, other than `extraBody`.
    private func assertEncodesEveryProperty(_ query: some Encodable, file: StaticString = #filePath, line: UInt = #line) throws {
        let properties = Mirror(reflecting: query).children.filter { $0.label != "extraBody" }
        // A property left `nil` here isn't encoded either way, so the count below couldn't tell whether encode(to:) handles it.
        let nilProperties = properties.filter { property in
            let mirror = Mirror(reflecting: property.value)
            return mirror.displayStyle == .optional && mirror.children.isEmpty
        }
        XCTAssertEqual(nilProperties.map(\.label), [], "Set every property in this test", file: file, line: line)
        XCTAssertEqual(try encoded(query).count, properties.count, file: file, line: line)
    }

    private func encoded(_ value: some Encodable) throws -> NSDictionary {
        try jsonDictionary(JSONEncoder().encode(value))
    }

    /// Without Objective-C bridging (Linux), `JSONSerialization` returns `[String: Any]`, which isn't an `NSDictionary`.
    private func jsonDictionary(_ data: Data) throws -> NSDictionary {
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        return NSDictionary(dictionary: object)
    }
}
