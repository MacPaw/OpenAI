//
//  ChatResult.swift
//
//
//  Created by Sergii Kryvoblotskyi on 02/04/2023.
//

import Foundation

public struct ChatResult: Codable, Equatable, Sendable {
    /// A unique identifier for the chat completion.
    public let id: String

    /// The Unix timestamp (in seconds) of when the chat completion was created.
    public let created: Int

    /// The model used for the chat completion.
    public let model: String

    /// The object type, which is always `chat.completion`.
    public let object: String

    /// Specifies the processing type used for serving the request.
    /// - If set to 'auto', then the request will be processed with the service tier configured in the Project settings. Unless otherwise configured, the Project will use 'default'.
    /// - If set to 'default', then the request will be processed with the standard pricing and performance for the selected model.
    /// - If set to '[flex](https://developers.openai.com/api/docs/guides/flex-processing)', then the request will be processed with the Flex Processing service tier.
    /// - To opt-in to [Fast mode](https://developers.openai.com/api/docs/guides/fast-mode) at the request level, include the `service_tier=fast` or `service_tier=priority` parameter for Responses or Chat Completions. The response will show `service_tier=priority` regardless of if you specify `service_tier=fast` or `priority` in your request.
    /// - When not set, the default behavior is 'auto'.
    ///
    /// When the `service_tier` parameter is set, the response body will include the `service_tier` value based on the processing mode actually used to serve the request. This response value may be different from the value set in the parameter.
    public let serviceTier: ServiceTier?

    /// This fingerprint represents the backend configuration that the model runs with.
    ///
    /// Can be used in conjunction with the `seed` request parameter to understand when backend changes have been made that might impact determinism.
    ///
    /// Note: Even though [API Reference - The chat completion object - system_fingerprint](https://platform.openai.com/docs/api-reference/chat/object#chat/object-system_fingerprint) declares the type as non-optional `string` - the response object may not contain the value, so we have had to make it optional `String?` in the Swift type.
    /// See https://github.com/MacPaw/OpenAI/issues/331 for more details on such a case
    @available(*, deprecated, message: "The OpenAI API marks system_fingerprint as deprecated.")
    public let systemFingerprint: String?

    /// A list of chat completion choices. Can be more than one if `n` is greater than 1.
    public let choices: [Choice]

    /// Usage statistics for the completion request.
    public let usage: Self.CompletionUsage?

    /// Set of 16 key-value pairs that can be attached to an object. This can be useful for storing additional information about the object in a structured format, and querying for objects via API or the dashboard.
    ///
    /// Keys are strings with a maximum length of 64 characters. Values are strings with a maximum length of 512 characters.
    public let metadata: [String: String]?

    /// Moderation results for the request input and generated output, if moderated completions were requested.
    public let moderation: Moderation?

    /// Following are fields that are not part of OpenAI API Reference, but are present in responses from other providers
    ///
    /// Perplexity
    /// Citations for the generated answer.
    /// https://docs.perplexity.ai/api-reference/chat-completions#response-citations
    public let citations: [String]?

    public enum CodingKeys: String, CodingKey {
        case id
        case object
        case created
        case model
        case choices
        case serviceTier = "service_tier"
        case systemFingerprint = "system_fingerprint"
        case usage
        case metadata
        case moderation
        case citations
    }
    
    init(id: String, created: Int, model: String, object: String, serviceTier: ServiceTier? = nil, systemFingerprint: String? = nil, choices: [Choice], usage: Self.CompletionUsage? = nil, metadata: [String: String]? = nil, moderation: Moderation? = nil, citations: [String]? = nil) {
        self.id = id
        self.created = created
        self.model = model
        self.object = object
        self.serviceTier = serviceTier
        self.systemFingerprint = systemFingerprint
        self.choices = choices
        self.usage = usage
        self.metadata = metadata
        self.moderation = moderation
        self.citations = citations
    }
    
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let parsingOptions = decoder.userInfo[.parsingOptions] as? ParsingOptions ?? []
        self.id = try container.decodeString(forKey: .id, parsingOptions: parsingOptions)
        self.object = try container.decodeString(forKey: .object, parsingOptions: parsingOptions)
        self.created = try container.decode(Int.self, forKey: .created)
        self.model = try container.decodeString(forKey: .model, parsingOptions: parsingOptions)
        self.choices = try container.decode([ChatResult.Choice].self, forKey: .choices)
        self.serviceTier = try container.decodeIfPresent(ServiceTier.self, forKey: .serviceTier)
        self.systemFingerprint = try container.decodeIfPresent(String.self, forKey: .systemFingerprint)
        // It seems to be possible that in some cases `usage` may be neither a full object nor `null`
        // For example, whem model's response is not a content, but `refusal`
        // See: https://github.com/MacPaw/OpenAI/issues/338 for more details
        self.usage = try? container.decodeIfPresent(ChatResult.CompletionUsage.self, forKey: .usage)
        // Other providers may send these fields in another shape, so a mismatch doesn't fail the whole response.
        do {
            self.metadata = try container.decodeIfPresent([String: String].self, forKey: .metadata)
        } catch is DecodingError {
            self.metadata = nil
        }
        do {
            self.moderation = try container.decodeIfPresent(Moderation.self, forKey: .moderation)
        } catch is DecodingError {
            self.moderation = nil
        }
        self.citations = try container.decodeIfPresent([String].self, forKey: .citations)
    }
    
    public struct Choice: Codable, Equatable, Sendable {
        /// The index of the choice in the list of choices.
        public let index: Int
        /// Log probability information for the choice.
        public let logprobs: Self.ChoiceLogprobs?
        /// A chat completion message generated by the model.
        public let message: Self.Message
        /// The reason the model stopped generating tokens. This will be `stop` if the model hit a natural stop point or a provided stop sequence, `length` if the maximum number of tokens specified in the request was reached, `content_filter` if content was omitted due to a flag from our content filters, `tool_calls` if the model called a tool, or `function_call` (deprecated) if the model called a function.
        ///
        /// Read the [Model Spec](https://model-spec.openai.com/2025-12-18.html) for more.
        public let finishReason: String
        
        public struct Message: Codable, Equatable, Sendable {
            /// The contents of the message.
            public let content: String?
            /// The refusal message generated by the model.
            public let refusal: String?
            /// The role of the author of this message.
            public let role: String
            /// Annotations for the message, when applicable, as when using the [web search tool](https://developers.openai.com/api/docs/guides/tools-web-search).
            ///
            /// This field is declared non-optional in OpenAI API reference, but to not make breaking changes for our users that use this SDK for other providers like DeepSeek, made it optional for now
            /// See https://github.com/MacPaw/OpenAI/issues/293
            public let annotations: [Annotation]?
            /// If the audio output modality is requested, this object contains data about the audio response from the model.
            /// [Learn more](https://developers.openai.com/api/docs/guides/audio).
            public let audio: Audio?
            /// The tool calls generated by the model, such as function calls.
            ///
            /// This field is declared not-optional in OpenAI API reference. But it seems that under some conditions it may not be present in a response.
            /// See https://github.com/MacPaw/OpenAI/issues/293
            public let toolCalls: [ChatQuery.ChatCompletionMessageParam.AssistantMessageParam.ToolCallParam]?
            
            /// Following are fields that are not part of OpenAI but are present in responses from other providers
            
            /// Value for `reasoning` field in response.
            ///
            /// Provided by:
            /// - Gemini (in OpenAI compatibility mode)
            ///   https://github.com/MacPaw/OpenAI/issues/283#issuecomment-2711396735
            /// - OpenRouter
            internal let _reasoning: String?

            /// Value for `reasoning_content` field.
            ///
            /// Provided by:
            /// - Deepseek
            ///   https://api-docs.deepseek.com/api/create-chat-completion#responses
            internal let _reasoningContent: String?

            /// Reasoning content.
            ///
            /// Supported response fields:
            /// - `reasoning` (Gemini, OpenRouter)
            /// - `reasoning_content` (Deepseek)
            public var reasoning: String? {
                _reasoning ?? _reasoningContent
            }

            public enum CodingKeys: String, CodingKey {
                case content, refusal, role, annotations, audio, toolCalls = "tool_calls"
                case _reasoning = "reasoning"
                case _reasoningContent = "reasoning_content"
            }
            
            public struct Audio: Codable, Equatable, Sendable {
                /// Base64 encoded audio bytes generated by the model, in the format specified in the request.
                public let data: String
                /// The Unix timestamp (in seconds) for when this audio response will no longer be accessible on the server for use in multi-turn conversations.
                public let expiresAt: Int
                /// Unique identifier for this audio response.
                public let id: String
                /// Transcript of the audio generated by the model.
                public let transcript: String
                
                public enum CodingKeys: String, CodingKey {
                    case data
                    case expiresAt = "expires_at"
                    case id, transcript
                }
            }
        }

        public struct ChoiceLogprobs: Codable, Equatable, Sendable {
            /// A list of message content tokens with log probability information.
            public let content: [Self.ChatCompletionTokenLogprob]?
            /// A list of message refusal tokens with log probability information.
            public let refusal: [Self.ChatCompletionTokenLogprob]?

            public struct ChatCompletionTokenLogprob: Codable, Equatable, Sendable {

                /// The token.
                public let token: String
                /// A list of integers representing the UTF-8 bytes representation of the token.
                /// Useful in instances where characters are represented by multiple tokens and
                /// their byte representations must be combined to generate the correct text
                /// representation. Can be `null` if there is no bytes representation for the token.
                public let bytes: [Int]?
                /// The log probability of this token, if it is within the top 20 most likely tokens. Otherwise, the value `-9999.0` is used to signify that the token is very unlikely.
                public let logprob: Double
                /// List of the most likely tokens and their log probability, at this token position.
                /// The number of entries may be fewer than the requested `top_logprobs`.
                public let topLogprobs: [TopLogprob]

                public struct TopLogprob: Codable, Equatable, Sendable {

                    /// The token.
                    public let token: String
                    /// A list of integers representing the UTF-8 bytes representation of the token.
                    /// Useful in instances where characters are represented by multiple tokens and their byte representations must be combined to generate the correct text representation. Can be `null` if there is no bytes representation for the token.
                    public let bytes: [Int]?
                    /// The log probability of this token, if it is within the top 20 most likely tokens. Otherwise, the value `-9999.0` is used to signify that the token is very unlikely.
                    public let logprob: Double
                }

                public enum CodingKeys: String, CodingKey {
                    case token
                    case bytes
                    case logprob
                    case topLogprobs = "top_logprobs"
                }
            }
        }

        public enum CodingKeys: String, CodingKey {
            case index
            case logprobs
            case message
            case finishReason = "finish_reason"
        }

        public enum FinishReason: String, Codable, Equatable, Sendable {
            case stop
            case length
            case toolCalls = "tool_calls"
            case contentFilter = "content_filter"
            case functionCall = "function_call"
            case error
        }
    }

    public struct CompletionUsage: Codable, Equatable, Sendable {
        /// Number of tokens in the generated completion.
        public let completionTokens: Int
        /// Number of tokens in the prompt.
        public let promptTokens: Int
        /// Total number of tokens used in the request (prompt + completion).
        public let totalTokens: Int
        /// Breakdown of tokens used in the prompt.
        public let promptTokensDetails: PromptTokensDetails?
        /// Breakdown of tokens used in a completion.
        public let completionTokensDetails: CompletionTokensDetails?

        public init(
            completionTokens: Int,
            promptTokens: Int,
            totalTokens: Int,
            promptTokensDetails: PromptTokensDetails? = nil,
            completionTokensDetails: CompletionTokensDetails? = nil
        ) {
            self.completionTokens = completionTokens
            self.promptTokens = promptTokens
            self.totalTokens = totalTokens
            self.promptTokensDetails = promptTokensDetails
            self.completionTokensDetails = completionTokensDetails
        }

        public struct PromptTokensDetails: Codable, Equatable, Sendable {
            /// Audio input tokens present in the prompt.
            public let audioTokens: Int?
            /// Cached tokens present in the prompt.
            public let cachedTokens: Int?
            /// Text input tokens present in the prompt.
            public let textTokens: Int?
            /// Image input tokens present in the prompt.
            public let imageTokens: Int?
            /// The unadjusted number of prompt tokens written to cache.
            public let cacheWriteTokens: Int?

            enum CodingKeys: String, CodingKey {
                case audioTokens = "audio_tokens"
                case cachedTokens = "cached_tokens"
                case textTokens = "text_tokens"
                case imageTokens = "image_tokens"
                case cacheWriteTokens = "cache_write_tokens"
            }

            public init(audioTokens: Int, cachedTokens: Int) {
                self.audioTokens = audioTokens
                self.cachedTokens = cachedTokens
                self.textTokens = nil
                self.imageTokens = nil
                self.cacheWriteTokens = nil
            }
        }

        public struct CompletionTokensDetails: Codable, Equatable, Sendable {
            /// When using Predicted Outputs, the number of tokens in the prediction that appeared in the completion.
            public let acceptedPredictionTokens: Int?
            /// Audio output tokens generated by the model.
            public let audioTokens: Int?
            /// Tokens generated by the model for reasoning.
            public let reasoningTokens: Int?
            /// Text output tokens generated by the model.
            public let textTokens: Int?
            /// When using Predicted Outputs, the number of tokens in the prediction that did not appear in the completion.
            /// However, like reasoning tokens, these tokens are still counted in the total completion tokens for purposes of billing, output, and context window limits.
            public let rejectedPredictionTokens: Int?

            public init(
                acceptedPredictionTokens: Int? = nil,
                audioTokens: Int? = nil,
                reasoningTokens: Int? = nil,
                rejectedPredictionTokens: Int? = nil
            ) {
                self.acceptedPredictionTokens = acceptedPredictionTokens
                self.audioTokens = audioTokens
                self.reasoningTokens = reasoningTokens
                self.textTokens = nil
                self.rejectedPredictionTokens = rejectedPredictionTokens
            }

            enum CodingKeys: String, CodingKey {
                case acceptedPredictionTokens = "accepted_prediction_tokens"
                case audioTokens = "audio_tokens"
                case reasoningTokens = "reasoning_tokens"
                case textTokens = "text_tokens"
                case rejectedPredictionTokens = "rejected_prediction_tokens"
            }
        }

        enum CodingKeys: String, CodingKey {
            case completionTokens = "completion_tokens"
            case promptTokens = "prompt_tokens"
            case totalTokens = "total_tokens"
            case promptTokensDetails = "prompt_tokens_details"
            case completionTokensDetails = "completion_tokens_details"
        }
    }

    /// Moderation results or errors for the request input and generated output.
    public struct Moderation: Codable, Equatable, Sendable {
        /// Moderation for the request input.
        public let input: Outcome
        /// Moderation for the generated output.
        public let output: Outcome

        public enum Outcome: Codable, Equatable, Sendable {
            /// Successful moderation results for the request input or generated output.
            case results(Results)
            /// An error produced while attempting moderation.
            case error(Components.Schemas.ModerationErrorBody)

            private enum CodingKeys: String, CodingKey {
                case type
            }

            public init(from decoder: any Decoder) throws {
                let container = try decoder.container(keyedBy: CodingKeys.self)
                let type = try container.decode(String.self, forKey: .type)
                switch type {
                case "moderation_results":
                    self = .results(try Results(from: decoder))
                case "error":
                    self = .error(try Components.Schemas.ModerationErrorBody(from: decoder))
                default:
                    throw DecodingError.dataCorruptedError(forKey: .type, in: container, debugDescription: "Unknown moderation type: \(type)")
                }
            }

            public func encode(to encoder: any Encoder) throws {
                switch self {
                case .results(let results):
                    try results.encode(to: encoder)
                case .error(let error):
                    try error.encode(to: encoder)
                }
            }
        }

        public struct Results: Codable, Equatable, Sendable {
            /// The object type, which is always `moderation_results`.
            public let type: String
            /// The moderation model used to generate the results.
            public let model: String
            /// A list of moderation results.
            public let results: [Components.Schemas.ModerationResultBody]
        }
    }
}

extension ChatQuery.ChatCompletionMessageParam {

    public init(from decoder: Decoder) throws {
        let messageContainer = try decoder.container(keyedBy: Self.ChatCompletionMessageParam.CodingKeys.self)
        switch try messageContainer.decode(Role.self, forKey: .role) {
        case .system:
            self = try .system(.init(from: decoder))
        case .developer:
            self = try .developer(.init(from: decoder))
        case .user:
            self = try .user(.init(from: decoder))
        case .assistant:
            self = try .assistant(.init(from: decoder))
        case .tool:
            self = try .tool(.init(from: decoder))
        }
    }
}

extension ChatQuery.ChatCompletionMessageParam.UserMessageParam.Content {
    enum ContentDecodingError: Error {
        case unableToDecodeNeitherOfPossibleTypes(Decoder, [Error])
    }
    
    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        
        var errors: [Error] = []
        do {
            let string = try container.decode(String.self)
            self = .string(string)
            return
        } catch {
            errors.append(error)
        }
        
        do {
            let contentParts = try container.decode([ChatQuery.ChatCompletionMessageParam.UserMessageParam.Content.ContentPart].self)
            self = .contentParts(contentParts)
            return
        } catch {
            errors.append(error)
        }
        
        throw ContentDecodingError.unableToDecodeNeitherOfPossibleTypes(decoder, errors)
    }
}
