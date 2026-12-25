//
//  ChatResultTests.swift
//  OpenAI
//
//  Created by Oleksii Nezhyborets on 02.04.2025.
//

import XCTest
@testable import OpenAI

final class ChatResultTests: XCTestCase {
    private let decoder = JSONDecoder()
    
    func testDecodeFailsForMissingId() {
        let jsonString = """
            {
                "object": "chat.completion",
                "model": "gpt-4"
            }
            """
        
        // no relaxing options
        do {
            _ = try decode(jsonString)
            XCTFail("Should throw error")
        } catch let error as DecodingError {
            switch error {
            case .keyNotFound(let key, _):
                XCTAssertEqual(key as! ChatResult.CodingKeys, ChatResult.CodingKeys.id)
            default:
                XCTFail("Unexpected error")
            }
        } catch {
            XCTFail("Unexpected error")
        }
    }
    
    func testDecodeMissingIdSucceedsWithRelaxedOptions() throws {
        // mock json with missing id
        let jsonString = """
            {
                "object": "chat.completion",
                "created": 1677652288,
                "model": "gpt-4",
                "choices": [],
                "system_fingerprint": null
            }
            """
        
        decoder.userInfo = [.parsingOptions: ParsingOptions.relaxed]
        let chatResult = try decode(jsonString)
        XCTAssertEqual(chatResult.id, "")
    }
    
    func testThrowsErrorIfOptionsNotSufficient() throws {
        let jsonString = """
            {
                "object": "chat.completion",
                "created": 1677652288,
                "model": "gpt-4",
                "choices": []
            }
            """
        
        decoder.userInfo = [.parsingOptions: ParsingOptions.fillRequiredFieldIfValueNotFound]
        do {
            _ = try decode(jsonString)
            XCTFail("Should throw error")
        } catch let error as DecodingError {
            switch error {
            case .keyNotFound(let key, _):
                XCTAssertEqual(key as! ChatResult.CodingKeys, ChatResult.CodingKeys.id)
            default:
                XCTFail("Unexpected error")
            }
        } catch {
            XCTFail("Unexpected error")
        }
    }
    
    func testParseNullSystemFingerprintWithDefaultParsingOptions() throws {
        let jsonString = """
            {
                "id": "some_id",
                "object": "chat.completion",
                "created": 1677652288,
                "model": "gpt-4",
                "choices": [],
                "system_fingerprint": null
            }
            """
        
        let jsonDict = try JSONSerialization.jsonObject(with: jsonString.data(using: .utf8)!) as! [String: Any]
        
        XCTAssertEqual(jsonDict["model"] as! String, "gpt-4", "Invalid json mock")
        XCTAssertTrue(jsonDict["system_fingerprint"] is NSNull, "The field is expected to be missing or null")
        let chatResult = try decode(jsonString)
        XCTAssertEqual(chatResult.model, "gpt-4")
        XCTAssertEqual(chatResult.systemFingerprint, nil)
    }
    
    /// [Issue 338](https://github.com/MacPaw/OpenAI/issues/338)
    func testParseEmptyUsage() throws {
        let jsonString = """
            {
                "id": "some_id",
                "object": "chat.completion",
                "created": 1677652288,
                "model": "gpt-4",
                "choices": [],
                "usage": {}
            }
            """
        
        let jsonData = jsonString.data(using: .utf8)!
        let chatResult = try JSONDecoder().decode(ChatResult.self, from: jsonData)
        XCTAssertEqual(chatResult.model, "gpt-4")
        XCTAssertEqual(chatResult.usage, nil)
    }
    
    /// [Issue 338](https://github.com/MacPaw/OpenAI/issues/338)
    func testParseEmptyUsageStream() throws {
        let jsonString = """
            {
                "id": "some_id",
                "object": "chat.completion",
                "created": 1677652288,
                "model": "gpt-4",
                "choices": [],
                "usage": {}
            }
            """
        
        let jsonData = jsonString.data(using: .utf8)!
        let chatStreamResult = try JSONDecoder().decode(ChatStreamResult.self, from: jsonData)
        XCTAssertEqual(chatStreamResult.model, "gpt-4")
        XCTAssertEqual(chatStreamResult.usage, nil)
    }
    
    func testDecodeServiceTier() throws {
        let jsonString = """
            {
                "id": "some_id",
                "object": "chat.completion",
                "created": 1677652288,
                "model": "gpt-4",
                "choices": [],
                "service_tier": "flex"
            }
            """
        
        let result = try decode(jsonString)
        XCTAssertEqual(result.serviceTier, .flexTier)
    }
    
    func testDecodeMessageAudio() throws {
        let jsonString = """
            {
                "id": "some_id",
                "object": "chat.completion",
                "created": 1677652288,
                "model": "gpt-audio-1.5",
                "choices": [
                    {
                        "index": 0,
                        "finish_reason": "stop",
                        "message": {
                            "role": "assistant",
                            "content": null,
                            "refusal": null,
                            "audio": {
                                "id": "audio_abc123",
                                "data": "ZmFrZS1hdWRpby1ieXRlcw==",
                                "expires_at": 1677655888,
                                "transcript": "Hello there"
                            }
                        }
                    }
                ]
            }
            """
        
        let audio = try XCTUnwrap(decode(jsonString).choices.first?.message.audio)
        XCTAssertEqual(audio.id, "audio_abc123")
        XCTAssertEqual(audio.data, "ZmFrZS1hdWRpby1ieXRlcw==")
        XCTAssertEqual(audio.expiresAt, 1677655888)
        XCTAssertEqual(audio.transcript, "Hello there")
        XCTAssertEqual(Data(base64Encoded: audio.data), Data("fake-audio-bytes".utf8))
    }
    
    func testDecodeAudioTokenUsage() throws {
        let jsonString = """
            {
                "id": "some_id",
                "object": "chat.completion",
                "created": 1677652288,
                "model": "gpt-audio-1.5",
                "choices": [],
                "usage": {
                    "prompt_tokens": 60,
                    "completion_tokens": 40,
                    "total_tokens": 100,
                    "prompt_tokens_details": {
                        "audio_tokens": 55,
                        "cached_tokens": 0
                    },
                    "completion_tokens_details": {
                        "audio_tokens": 35
                    }
                }
            }
            """
        
        let usage = try XCTUnwrap(decode(jsonString).usage)
        XCTAssertEqual(usage.promptTokensDetails?.audioTokens, 55)
        XCTAssertEqual(usage.completionTokensDetails?.audioTokens, 35)
    }
    
    func testPromptTokensDetailsMemberwiseInit() {
        let details = ChatResult.CompletionUsage.PromptTokensDetails(audioTokens: 3, cachedTokens: 7)
        let usage = ChatResult.CompletionUsage(
            completionTokens: 1, promptTokens: 2, totalTokens: 3, promptTokensDetails: details
        )
        XCTAssertEqual(usage.promptTokensDetails?.audioTokens, 3)
        XCTAssertEqual(usage.promptTokensDetails?.cachedTokens, 7)
    }

    func testUsageDecodesWhenPromptTokensDetailsOmitsAudioTokens() throws {
        // Some OpenAI-compatible providers (e.g. DeepSeek, Gemini) only send `cached_tokens`.
        let jsonString = """
            {
                "id": "chatcmpl-1",
                "object": "chat.completion",
                "created": 1677652288,
                "model": "deepseek-chat",
                "choices": [],
                "usage": {
                    "prompt_tokens": 60,
                    "completion_tokens": 40,
                    "total_tokens": 100,
                    "prompt_tokens_details": {
                        "cached_tokens": 12
                    }
                }
            }
            """
        
        decoder.userInfo = [.parsingOptions: ParsingOptions.relaxed]
        let usage = try XCTUnwrap(decode(jsonString).usage)
        XCTAssertEqual(usage.totalTokens, 100)
        XCTAssertEqual(usage.promptTokensDetails?.cachedTokens, 12)
        XCTAssertNil(usage.promptTokensDetails?.audioTokens)
    }
    
    func testDecodePromptTokensDetailsWithCachedTokensOnly() throws {
        let usage = try XCTUnwrap(decodeUsage(promptTokensDetails: #"{ "cached_tokens": 12 }"#))
        XCTAssertEqual(usage.totalTokens, 100)
        XCTAssertEqual(usage.promptTokensDetails?.cachedTokens, 12)
        XCTAssertNil(usage.promptTokensDetails?.audioTokens)
    }
    
    func testDecodePromptTokensDetailsWithAudioTokensOnly() throws {
        let usage = try XCTUnwrap(decodeUsage(promptTokensDetails: #"{ "audio_tokens": 55 }"#))
        XCTAssertEqual(usage.totalTokens, 100)
        XCTAssertEqual(usage.promptTokensDetails?.audioTokens, 55)
        XCTAssertNil(usage.promptTokensDetails?.cachedTokens)
    }
    
    func testDecodeEmptyPromptTokensDetails() throws {
        let usage = try XCTUnwrap(decodeUsage(promptTokensDetails: "{}"))
        XCTAssertEqual(usage.totalTokens, 100)
        XCTAssertNil(usage.promptTokensDetails?.audioTokens)
        XCTAssertNil(usage.promptTokensDetails?.cachedTokens)
    }
    
    func testDecodeScaleServiceTier() throws {
        let result = try decodeResult(with: #""service_tier": "scale""#)
        XCTAssertEqual(result.serviceTier, .scale)
    }
    
    func testDecodeFastServiceTier() throws {
        let result = try decodeResult(with: #""service_tier": "fast""#)
        XCTAssertEqual(result.serviceTier, .fast)
    }
    
    func testDecodeTextImageAndCacheWriteTokens() throws {
        let usage = try XCTUnwrap(decodeUsage(promptTokensDetails: #"{ "text_tokens": 1, "image_tokens": 2, "cache_write_tokens": 3 }"#))
        XCTAssertEqual(usage.promptTokensDetails?.textTokens, 1)
        XCTAssertEqual(usage.promptTokensDetails?.imageTokens, 2)
        XCTAssertEqual(usage.promptTokensDetails?.cacheWriteTokens, 3)
    }
    
    func testDecodeCompletionTextTokens() throws {
        let result = try decodeResult(with: """
            "usage": {
                "prompt_tokens": 60,
                "completion_tokens": 40,
                "total_tokens": 100,
                "completion_tokens_details": { "text_tokens": 40 }
            }
            """)
        XCTAssertEqual(result.usage?.completionTokensDetails?.textTokens, 40)
    }
    
    func testDecodeMetadata() throws {
        let result = try decodeResult(with: #""metadata": { "user": "42" }"#)
        XCTAssertEqual(result.metadata, ["user": "42"])
    }
    
    func testDecodeMetadataWithNonStringValue() throws {
        let result = try decodeResult(with: #""metadata": { "user": 42 }"#)
        XCTAssertEqual(result.id, "some_id")
        XCTAssertNil(result.metadata)
    }
    
    func testDecodeModerationResultsAndError() throws {
        let result = try decodeResult(with: """
            "moderation": {
                "input": {
                    "type": "moderation_results",
                    "model": "omni-moderation-latest",
                    "results": [
                        {
                            "type": "moderation_result",
                            "model": "omni-moderation-latest",
                            "flagged": true,
                            "categories": { "violence": true },
                            "category_scores": { "violence": 0.9 },
                            "category_applied_input_types": { "violence": ["text"] }
                        }
                    ]
                },
                "output": { "type": "error", "code": "server_error", "message": "Moderation failed" }
            }
            """)
        let moderation = try XCTUnwrap(result.moderation)
        guard case .results(let input) = moderation.input, case .error(let output) = moderation.output else {
            return XCTFail("Unexpected moderation: \(moderation)")
        }
        XCTAssertEqual(input.model, "omni-moderation-latest")
        XCTAssertEqual(input.results.map(\.flagged), [true])
        XCTAssertEqual(output.code, "server_error")
        XCTAssertEqual(output.message, "Moderation failed")
        
        let encoded = try JSONEncoder().encode(result)
        XCTAssertEqual(try JSONDecoder().decode(ChatResult.self, from: encoded), result)
    }
    
    func testDecodeNullModeration() throws {
        let result = try decodeResult(with: #""moderation": null"#)
        XCTAssertNil(result.moderation)
    }
    
    func testDecodeUnknownModerationType() throws {
        let result = try decodeResult(with: #""moderation": { "input": { "type": "other" }, "output": { "type": "other" } }"#)
        XCTAssertEqual(result.id, "some_id")
        XCTAssertNil(result.moderation)
    }
    
    /// Decodes a result with 100 total tokens and the given `prompt_tokens_details`, using the default parsing options.
    private func decodeUsage(promptTokensDetails: String) throws -> ChatResult.CompletionUsage? {
        try decodeResult(with: """
            "usage": {
                "prompt_tokens": 60,
                "completion_tokens": 40,
                "total_tokens": 100,
                "prompt_tokens_details": \(promptTokensDetails)
            }
            """).usage
    }
    
    /// Decodes a result that has the required fields and the given one.
    private func decodeResult(with field: String) throws -> ChatResult {
        try decode("""
            {
                "id": "some_id",
                "object": "chat.completion",
                "created": 1677652288,
                "model": "gpt-4",
                "choices": [],
                \(field)
            }
            """)
    }
    
    private func decode(_ jsonString: String) throws -> ChatResult {
        let jsonData = jsonString.data(using: .utf8)!
        return try decoder.decode(ChatResult.self, from: jsonData)
    }
}
