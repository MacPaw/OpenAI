//
//  CreateModelResponseQuery.swift
//  OpenAI
//
//  Created by Oleksii Nezhyborets on 26.03.2025.
//

import Foundation

public struct CreateModelResponseQuery: Codable, Equatable, Sendable {
    public typealias Schemas = Components.Schemas
    public typealias ResponseProperties = Schemas.ResponseProperties
    
    /// Text, image, or file inputs to the model, used to generate a response.
    ///
    /// Learn more:
    /// [Text inputs and outputs](https://platform.openai.com/docs/guides/text)
    /// [Image inputs](https://platform.openai.com/docs/guides/images)
    /// [File inputs](https://platform.openai.com/docs/guides/pdf-files)
    /// [Conversation state](https://platform.openai.com/docs/guides/conversation-state)
    /// [Function calling](https://platform.openai.com/docs/guides/function-calling)
    public let input: Input
    
    /// Model ID used to generate the response, like `gpt-4o` or `o1`. OpenAI offers a wide range of models with different capabilities, performance characteristics, and price points.
    /// Refer to the [model guide](https://platform.openai.com/docs/models) to browse and compare available models.
    ///
    /// Optional when referencing a stored prompt by `prompt_id` (via `prompt`), in which case the model is taken from the prompt configuration.
    public let model: String?
    
    /// Specify additional output data to include in the model response.
    ///
    /// Currently supported values are:
    /// - `file_search_call.results`: Include the search results of the file search tool call.
    /// - `message.input_image.image_url`: Include image urls from the input message.
    /// - `computer_call_output.output.image_url`: Include image urls from the computer call output.
    /// - `reasoning.encrypted_content`: Includes an encrypted version of reasoning tokens in reasoning item outputs. This enables reasoning items to be used in multi-turn conversations when using the Responses API statelessly (like when the `store` parameter is set to `false`, or when an organization is enrolled in the zero data retention program).
    /// - `code_interpreter_call.outputs`: Includes the outputs of python code execution in code interpreter tool call items.
    public let include: [Schemas.IncludeEnum]?
    
    /// Whether to run the model response in the background. [Learn more](https://platform.openai.com/docs/guides/background).
    public let background: Bool?
    
    /// Context management configuration for this request.
    public let contextManagement: [Schemas.ContextManagementParam]?
    
    /// Inserts a system (or developer) message as the first item in the model's context.
    ///
    /// When using along with `previousResponseId`, the instructions from a previous response will not be carried over to the next response.
    /// This makes it simple to swap out system (or developer) messages in new responses.
    public let instructions: String?
    
    /// An upper bound for the number of tokens that can be generated for a response, including visible output tokens and [reasoning tokens](https://platform.openai.com/docs/guides/reasoning).
    public let maxOutputTokens: Int?
    
    /// Set of 16 key-value pairs that can be attached to an object.
    /// This can be useful for storing additional information about the object in a structured format, and querying for objects via API or the dashboard.
    ///
    /// Keys are strings with a maximum length of 64 characters.
    /// Values are strings with a maximum length of 512 characters.
    public let metadata: Schemas.Metadata?
    
    /// Whether to allow the model to run tool calls in parallel.
    public let parallelToolCalls: Bool?
    
    /// The unique ID of the previous response to the model. Use this to create multi-turn conversations.
    /// Learn more about [conversation state](https://platform.openai.com/docs/guides/conversation-state).
    public let previousResponseId: String?
    
    /// Reference to a prompt template and its variables. [Learn more](https://platform.openai.com/docs/guides/text?api-mode=responses#reusable-prompts).
    public let prompt: Schemas.Prompt?

    /// Used by OpenAI to cache responses for similar requests to optimize your cache hit rates.
    /// Replaces the `user` field. [Learn more](https://platform.openai.com/docs/guides/prompt-caching).
    public let promptCacheKey: String?

    /// **o-series models only**
    ///
    /// Configuration options for [reasoning models](https://platform.openai.com/docs/guides/reasoning).
    public let reasoning: Schemas.Reasoning?
    
    /// Specifies the latency tier to use for processing the request. This parameter is relevant for customers subscribed to the scale tier service:
    ///
    /// - If set to 'auto', and the Project is Scale tier enabled, the system
    ///   will utilize scale tier credits until they are exhausted.
    /// - If set to 'auto', and the Project is not Scale tier enabled, the request will be processed using the default service tier with a lower uptime SLA and no latency guarantee.
    /// - If set to 'default', the request will be processed using the default service tier with a lower uptime SLA and no latency guarantee.
    /// - If set to 'flex', the request will be processed with the Flex Processing service tier. [Learn more](https://platform.openai.com/docs/guides/flex-processing).
    /// - When not set, the default behavior is 'auto'.
    ///
    /// When this parameter is set, the response body will include the `service_tier` utilized.
    public let serviceTier: ServiceTier?
    
    /// Whether to store the generated model response for later retrieval via API.
    public let store: Bool?
    
    /// If set to true, the model response data will be streamed to the client as it is generated using [server-sent events](https://developer.mozilla.org/en-US/docs/Web/API/Server-sent_events/Using_server-sent_events#Event_stream_format).
    /// See the [Streaming section](https://platform.openai.com/docs/api-reference/responses-streaming) below for more information.
    public let stream: Bool?
    
    /// What sampling temperature to use, between 0 and 2. Higher values like 0.8 will make the output more random, while lower values like 0.2 will make it more focused and deterministic.
    ///
    /// We generally recommend altering this or `topP` but not both.
    public let temperature: Double?
    
    /// Configuration options for a text response from the model. Can be plain text or structured JSON data.
    /// Learn more:
    /// * [Text inputs and outputs](https://platform.openai.com/docs/guides/text)
    /// * [Structured Outputs](https://platform.openai.com/docs/guides/structured-outputs)
    public let text: TextResponseConfigurationOptions?
    
    /// How the model should select which tool (or tools) to use when generating a response.
    /// See the `tools` parameter to see how to specify which tools the model can call.
    public let toolChoice: Schemas.ToolChoiceParam?
    
    /// An array of tools the model may call while generating a response. You can specify which tool to use by setting the `toolChoice` parameter.
    ///
    /// The two categories of tools you can provide the model are:
    /// - **Built-in tools**: Tools that are provided by OpenAI that extend the model's capabilities, like [web search](https://platform.openai.com/docs/guides/tools-web-search) or [file search](https://platform.openai.com/docs/guides/tools-file-search).
    /// - **Function calls (custom tools):** Functions that are defined by you, enabling the model to call your own code.
    /// Learn more about [function calling](https://platform.openai.com/docs/guides/function-calling).
    public let tools: [Tool]?
    
    /// An alternative to sampling with temperature, called nucleus sampling, where the model considers the results of the tokens with topP probability mass.
    /// So 0.1 means only the tokens comprising the top 10% probability mass are considered.
    ///
    /// We generally recommend altering this or `temperature` but not both.
    public let topP: Double?
    
    /// The truncation strategy to use for the model response.
    /// - `auto`: If the context of this response and previous ones exceeds the model's context window size, the model will truncate the response to fit the context window by dropping input items in the middle of the conversation.
    /// - `disabled` (default): If a model response will exceed the context window size for a model, the request will fail with a 400 error.
    public let truncation: String?
    
    /// A unique identifier representing your end-user, which can help OpenAI to monitor and detect abuse.
    /// [Learn more](https://platform.openai.com/docs/guides/safety-best-practices#end-user-ids).
    public let user: String?

    /// Add additional JSON properties to the request
    ///
    /// Properties are added at the top level of the request body. A property with the same
    /// JSON name as a standard property overrides its value, as with `extra_body` in the
    /// [official Python SDK](https://github.com/openai/openai-python#undocumented-request-params).
    ///
    /// - Note: `extraBody` is only encoded. Decoding a `CreateModelResponseQuery` leaves it `nil`.
    public private(set) var extraBody: [String: AnyJSONDocument]? = nil
    
    public init(
        input: Input,
        model: String? = nil,
        include: [Schemas.IncludeEnum]? = nil,
        background: Bool? = nil,
        contextManagement: [Schemas.ContextManagementParam]? = nil,
        instructions: String? = nil,
        maxOutputTokens: Int? = nil,
        metadata: Schemas.Metadata? = nil,
        parallelToolCalls: Bool? = nil,
        previousResponseId: String? = nil,
        prompt: Schemas.Prompt? = nil,
        promptCacheKey: String? = nil,
        reasoning: Schemas.Reasoning? = nil,
        serviceTier: ServiceTier? = nil,
        store: Bool? = nil,
        stream: Bool? = nil,
        temperature: Double? = nil,
        text: TextResponseConfigurationOptions? = nil,
        toolChoice: Schemas.ToolChoiceParam? = nil,
        tools: [Tool]? = nil,
        topP: Double? = nil,
        truncation: String? = nil,
        user: String? = nil
    ) {
        self.init(
            input: input,
            model: model,
            include: include,
            background: background,
            contextManagement: contextManagement,
            instructions: instructions,
            maxOutputTokens: maxOutputTokens,
            metadata: metadata,
            parallelToolCalls: parallelToolCalls,
            previousResponseId: previousResponseId,
            prompt: prompt,
            promptCacheKey: promptCacheKey,
            reasoning: reasoning,
            serviceTier: serviceTier,
            store: store,
            stream: stream,
            temperature: temperature,
            text: text,
            toolChoice: toolChoice,
            tools: tools,
            topP: topP,
            truncation: truncation,
            user: user,
            extraBody: nil
        )
    }

    public init(
        input: Input,
        model: String? = nil,
        include: [Schemas.IncludeEnum]? = nil,
        background: Bool? = nil,
        contextManagement: [Schemas.ContextManagementParam]? = nil,
        instructions: String? = nil,
        maxOutputTokens: Int? = nil,
        metadata: Schemas.Metadata? = nil,
        parallelToolCalls: Bool? = nil,
        previousResponseId: String? = nil,
        prompt: Schemas.Prompt? = nil,
        promptCacheKey: String? = nil,
        reasoning: Schemas.Reasoning? = nil,
        serviceTier: ServiceTier? = nil,
        store: Bool? = nil,
        stream: Bool? = nil,
        temperature: Double? = nil,
        text: TextResponseConfigurationOptions? = nil,
        toolChoice: Schemas.ToolChoiceParam? = nil,
        tools: [Tool]? = nil,
        topP: Double? = nil,
        truncation: String? = nil,
        user: String? = nil,
        extraBody: [String: AnyJSONDocument]?
    ) {
        self.input = input
        self.model = model
        self.include = include
        self.background = background
        self.contextManagement = contextManagement
        self.instructions = instructions
        self.maxOutputTokens = maxOutputTokens
        self.metadata = metadata
        self.parallelToolCalls = parallelToolCalls
        self.previousResponseId = previousResponseId
        self.prompt = prompt
        self.promptCacheKey = promptCacheKey
        self.reasoning = reasoning
        self.serviceTier = serviceTier
        self.store = store
        self.stream = stream
        self.temperature = temperature
        self.text = text
        self.toolChoice = toolChoice
        self.tools = tools
        self.topP = topP
        self.truncation = truncation
        self.user = user
        self.extraBody = extraBody
    }
    
    private enum CodingKeys: String, CodingKey {
        case input
        case model
        case include
        case background
        case contextManagement = "context_management"
        case instructions
        case maxOutputTokens = "max_output_tokens"
        case metadata
        case parallelToolCalls = "parallel_tool_calls"
        case previousResponseId = "previous_response_id"
        case prompt
        case promptCacheKey = "prompt_cache_key"
        case reasoning
        case serviceTier = "service_tier"
        case store
        case stream
        case temperature
        case text
        case toolChoice = "tool_choice"
        case tools
        case topP = "top_p"
        case truncation
        case user
    }

    // Hand-written so that `extraBody` can be added as top-level fields.
    // Every stored property except `extraBody` must be encoded here; `ExtraBodyCodingTests` checks this.
    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)

        try container.encode(input, forKey: .input)
        try container.encodeIfPresent(model, forKey: .model)
        try container.encodeIfPresent(include, forKey: .include)
        try container.encodeIfPresent(background, forKey: .background)
        try container.encodeIfPresent(contextManagement, forKey: .contextManagement)
        try container.encodeIfPresent(instructions, forKey: .instructions)
        try container.encodeIfPresent(maxOutputTokens, forKey: .maxOutputTokens)
        try container.encodeIfPresent(metadata, forKey: .metadata)
        try container.encodeIfPresent(parallelToolCalls, forKey: .parallelToolCalls)
        try container.encodeIfPresent(previousResponseId, forKey: .previousResponseId)
        try container.encodeIfPresent(prompt, forKey: .prompt)
        try container.encodeIfPresent(promptCacheKey, forKey: .promptCacheKey)
        try container.encodeIfPresent(reasoning, forKey: .reasoning)
        try container.encodeIfPresent(serviceTier, forKey: .serviceTier)
        try container.encodeIfPresent(store, forKey: .store)
        try container.encodeIfPresent(stream, forKey: .stream)
        try container.encodeIfPresent(temperature, forKey: .temperature)
        try container.encodeIfPresent(text, forKey: .text)
        try container.encodeIfPresent(toolChoice, forKey: .toolChoice)
        try container.encodeIfPresent(tools, forKey: .tools)
        try container.encodeIfPresent(topP, forKey: .topP)
        try container.encodeIfPresent(truncation, forKey: .truncation)
        try container.encodeIfPresent(user, forKey: .user)

        try encoder.encodeExtraBody(extraBody)
    }
}
