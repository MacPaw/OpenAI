//
//  OpenAITests.swift
//
//
//  Created by Sergii Kryvoblotskyi on 18/01/2023.
//

import XCTest
@testable import OpenAI

class OpenAITests: XCTestCase {

    private var openAI: OpenAIProtocol!
    private let urlSession = URLSessionMock()
    
    override func setUp() async throws {
        let configuration = OpenAI.Configuration(token: "foo", organizationIdentifier: "bar", timeoutInterval: 14)
        self.openAI = OpenAI(configuration: configuration, session: self.urlSession, streamingSessionFactory: MockStreamingSessionFactory())
    }

    func testImages() async throws {
        let query = ImagesQuery(prompt: "White cat with heterochromia sitting on the kitchen table", model: .dall_e_2, n: 1, size: ._1024)
        let imagesResult = ImagesResult(created: 100, data: [
            .init(b64Json: nil, revisedPrompt: nil, url: "http://foo.bar")
        ])
        try self.stub(result: imagesResult)
        let result = try await openAI.images(query: query)
        XCTAssertEqual(result, imagesResult)
    }
    
    func testImagesError() async throws {
        let query = ImagesQuery(prompt: "White cat with heterochromia sitting on the kitchen table", n: 1, size: ._1024)
        let inError = APIError(message: "foo", type: "bar", param: "baz", code: "100")
        self.stub(error: inError)
        
        let apiError: APIError = try await XCTExpectError { try await openAI.images(query: query) }
        XCTAssertEqual(inError, apiError)
    }
    
    func testImageEdit() async throws {
        let query = ImageEditsQuery(images: [.jpeg(Data())], prompt: "White cat with heterochromia sitting on the kitchen table with a bowl of food", mask: Data(), n: 1, size: ._1024)
        let imagesResult = ImagesResult(created: 100, data: [
            .init(b64Json: nil, revisedPrompt: nil, url: "http://foo.bar")
        ])
        try self.stub(result: imagesResult)
        let result = try await openAI.imageEdits(query: query)
        XCTAssertEqual(result, imagesResult)
    }
    
    func testImageEditError() async throws {
        let query = ImageEditsQuery(images: [.jpeg(Data())], prompt: "White cat with heterochromia sitting on the kitchen table with a bowl of food", mask: Data(), n: 1, size: ._1024)
        let inError = APIError(message: "foo", type: "bar", param: "baz", code: "100")
        self.stub(error: inError)
        
        let apiError: APIError = try await XCTExpectError { try await openAI.imageEdits(query: query) }
        XCTAssertEqual(inError, apiError)
    }
    
    func testImageVariation() async throws {
        let query = ImageVariationsQuery(image: Data(), n: 1, size: "1024x1024")
        let imagesResult = ImagesResult(created: 100, data: [
            .init(b64Json: nil, revisedPrompt: nil, url: "http://foo.bar")
        ])
        try self.stub(result: imagesResult)
        let result = try await openAI.imageVariations(query: query)
        XCTAssertEqual(result, imagesResult)
    }
    
    func testImageVariationError() async throws {
        let query = ImageVariationsQuery(image: Data(), n: 1, size: "1024x1024")
        let inError = APIError(message: "foo", type: "bar", param: "baz", code: "100")
        self.stub(error: inError)
        
        let apiError: APIError = try await XCTExpectError { try await openAI.imageVariations(query: query) }
        XCTAssertEqual(inError, apiError)
    }
    
    func testChats() async throws {
        let query = makeChatQuery()
        let chatResult = makeChatResult()
       try self.stub(result: chatResult)
        
       let result = try await openAI.chats(query: query)
       XCTAssertEqual(result, chatResult)
    }
    
    func testChatQueryWithStructuredOutput() async throws {
        
        let chatResult = ChatResult(
            id: "id-12312", created: 100, model: .gpt3_5Turbo, object: "foo", serviceTier: nil, systemFingerprint: "fing",
            choices: [],
            usage: .init(completionTokens: 200, promptTokens: 100, totalTokens: 300, promptTokensDetails: nil),
            citations: nil
        )
        try self.stub(result: chatResult)
        
        let query = ChatQuery(
            messages: [.system(.init(content: .textContent("Return a structured response.")))],
            model: .gpt4_o,
            responseFormat: .jsonSchema(
                .init(name: "movie-info", schema: .derivedJsonSchema(MovieInfo.self))
            )
        )
        
        let result = try await openAI.chats(query: query)
        XCTAssertEqual(result, chatResult)
    }
    
    func testChatQueryWithDynamicStructuredOutput() async throws {
        
        let chatResult = ChatResult(
            id: "id-12312", created: 100, model: .gpt3_5Turbo, object: "foo", serviceTier: nil, systemFingerprint: "fing",
            choices: [],
            usage: .init(completionTokens: 200, promptTokens: 100, totalTokens: 300, promptTokensDetails: nil),
            citations: nil
        )
        try self.stub(result: chatResult)
        
        struct AnyEncodable: Encodable {

            private let _encode: (Encoder) throws -> Void
            public init<T: Encodable>(_ wrapped: T) {
                _encode = wrapped.encode
            }

            func encode(to encoder: Encoder) throws {
                try _encode(encoder)
            }
        }
        
        let schema = [
            "type": AnyEncodable("object"),
            "properties": AnyEncodable([
                "title": AnyEncodable([
                    "type": "string"
                ]),
                "director": AnyEncodable([
                    "type": "string"
                ]),
                "release": AnyEncodable([
                    "type": "string"
                ]),
                "genres": AnyEncodable([
                    "type": AnyEncodable("array"),
                    "items": AnyEncodable([
                        "type": AnyEncodable("string"),
                        "enum": AnyEncodable(["action", "drama", "comedy", "scifi"])
                    ])
                ]),
                "cast": AnyEncodable([
                    "type": AnyEncodable("array"),
                    "items": AnyEncodable([
                        "type": "string"
                    ])
                ])
            ]),
            "additionalProperties": AnyEncodable(false)
        ]
        let query = ChatQuery(
            messages: [.system(.init(content: .textContent("Return a structured response.")))],
            model: .gpt4_o,
            responseFormat: .jsonSchema(.init(name: "movie-info", schema: .dynamicJsonSchema(schema)))
        )
        
        let result = try await openAI.chats(query: query)
        XCTAssertEqual(result, chatResult)
    }

    func testChatsFunction() async throws {
        let query = ChatQuery(
            messages: [
                .system(.init(content: .textContent("You are Weather-GPT. You know everything about the weather."))),
                .user(.init(content: .string("What's the weather like in Boston?"))),
            ],
            model: .gpt3_5Turbo,
            toolChoice: .auto,
            tools: [
                .makeWeatherMock()
            ]
        )

        let chatResult = makeChatResult()
        try self.stub(result: chatResult)
        
        let result = try await openAI.chats(query: query)
        XCTAssertEqual(result, chatResult)
    }
    
    func testChatsError() async throws {
        let query = ChatQuery(messages: [
            .system(.init(content: .textContent("You are Librarian-GPT. You know everything about the books."))),
            .user(.init(content: .string("Who wrote Harry Potter?")))
        ], model: .gpt3_5Turbo)
        let inError = APIError(message: "foo", type: "bar", param: "baz", code: "100")
        self.stub(error: inError)

        let apiError: APIError = try await XCTExpectError { try await openAI.chats(query: query) }
        XCTAssertEqual(inError, apiError)
    }
    
    func testEmbeddings() async throws {
        let query = EmbeddingsQuery(
            input: .string("The food was delicious and the waiter..."),
            model: .textEmbeddingAda)
        let embeddingsResult = EmbeddingsResult(
            data: [
                .init(object: "id-sdasd", embedding: [0.1, 0.2, 0.3, 0.4], index: 0),
                .init(object: "id-sdasd1", embedding: [0.4, 0.1, 0.7, 0.1], index: 1),
                .init(object: "id-sdasd2", embedding: [0.8, 0.1, 0.2, 0.8], index: 2)
            ],
            model: .textEmbeddingAda,
            usage: .init(promptTokens: 10, totalTokens: 10),
            object: "embeddings")
        try self.stub(result: embeddingsResult)
        
        let result = try await openAI.embeddings(query: query)
        XCTAssertEqual(result, embeddingsResult)
    }
    
    func testEmbeddingsError() async throws {
        let query = EmbeddingsQuery(input: .string("The food was delicious and the waiter..."), model: .textEmbeddingAda)
        let inError = APIError(message: "foo", type: "bar", param: "baz", code: "100")
        self.stub(error: inError)

        let apiError: APIError = try await XCTExpectError { try await openAI.embeddings(query: query) }
        XCTAssertEqual(inError, apiError)
    }
    
    func testQueryString() throws {
        let pathParameter = APIPath.chats
        let result = APIPath.models.withPath(pathParameter)
        XCTAssertEqual(result, APIPath.models + "/" + pathParameter)
    }
    
    func testRetrieveModel() async throws {
        let query = ModelQuery(model: .gpt3_5Turbo)
        let modelResult = ModelResult(id: .gpt3_5Turbo, created: 999, object: "model", ownedBy: "openai")
        try self.stub(result: modelResult)
        
        let result = try await openAI.model(query: query)
        XCTAssertEqual(result, modelResult)
    }
    
    func testRetrieveModelError() async throws {
        let query = ModelQuery(model: .gpt3_5Turbo)
        let inError = APIError(message: "foo", type: "bar", param: "baz", code: "100")
        self.stub(error: inError)
        
        let apiError: APIError = try await XCTExpectError { try await openAI.model(query: query) }
        XCTAssertEqual(inError, apiError)
    }
    
    func testListModels() async throws {
        let listModelsResult = ModelsResult(data: [
            .init(id: "model-id-0", created: 7777, object: "model", ownedBy: "organization-owner"),
            .init(id: "model-id-1", created: 7777, object: "model", ownedBy: "organization-owner"),
            .init(id: "model-id-2", created: 7777, object: "model", ownedBy: "openai")
        ], object: "list")
        try self.stub(result: listModelsResult)
        
        let result = try await openAI.models()
        XCTAssertEqual(result, listModelsResult)
    }
    
    func testListModelsError() async throws {
        let inError = APIError(message: "foo", type: "bar", param: "baz", code: "100")
        self.stub(error: inError)
        
        let apiError: APIError = try await XCTExpectError { try await openAI.models() }
        XCTAssertEqual(inError, apiError)
    }
    
    func testModerations() async throws {
        let query = ModerationsQuery(input: "Hello, world!")
        let moderationsResult = ModerationsResult(id: "foo", model: .moderation, results: [
            .init(categories: .init(harassment: false, harassmentThreatening: false, hate: false, hateThreatening: false, selfHarm: false, selfHarmIntent: false, selfHarmInstructions: false, sexual: false, sexualMinors: false, violence: false, violenceGraphic: false),
                  categoryScores: .init(harassment: 0.1, harassmentThreatening: 0.1, hate: 0.1, hateThreatening: 0.1, selfHarm: 0.1, selfHarmIntent: 0.1, selfHarmInstructions: 0.1, sexual: 0.1, sexualMinors: 0.1, violence: 0.1, violenceGraphic: 0.1),
                  flagged: false)
        ])
        try self.stub(result: moderationsResult)
        
        let result = try await openAI.moderations(query: query)
        XCTAssertEqual(result, moderationsResult)
    }
    
    func testModerationsIteratorYieldsValues() {
        let categories = ModerationsResult.Moderation.Categories(harassment: true, harassmentThreatening: false, hate: false, hateThreatening: false, selfHarm: false, selfHarmIntent: false, selfHarmInstructions: false, sexual: false, sexualMinors: false, violence: false, violenceGraphic: false, illicit: true, illicitViolent: false)
        let flags = Dictionary(uniqueKeysWithValues: categories.map { ($0.0, $0.1) })
        XCTAssertEqual(flags.count, 13)
        XCTAssertEqual(flags["harassment"], true)
        XCTAssertEqual(flags["illicit"], true)
        XCTAssertEqual(flags["illicit/violent"], false)

        let categoryScores = ModerationsResult.Moderation.CategoryScores(harassment: 0.9, harassmentThreatening: 0.1, hate: 0.1, hateThreatening: 0.1, selfHarm: 0.1, selfHarmIntent: 0.1, selfHarmInstructions: 0.1, sexual: 0.1, sexualMinors: 0.1, violence: 0.1, violenceGraphic: 0.1, illicit: 0.7, illicitViolent: 0.2)
        let scores = Dictionary(uniqueKeysWithValues: categoryScores.map { ($0.0, $0.1) })
        XCTAssertEqual(scores.count, 13)
        XCTAssertEqual(scores["harassment"], 0.9)
        XCTAssertEqual(scores["illicit"], 0.7)
        XCTAssertEqual(scores["illicit/violent"], 0.2)
    }

    func testModerationsDecodesIllicitCategories() throws {
        let json = """
        {"id":"modr-1","model":"omni-moderation-latest","results":[{"flagged":true,
        "categories":{"harassment":false,"harassment/threatening":false,"hate":false,"hate/threatening":false,"self-harm":false,"self-harm/intent":false,"self-harm/instructions":false,"sexual":false,"sexual/minors":false,"violence":false,"violence/graphic":false,"illicit":true,"illicit/violent":false},
        "category_scores":{"harassment":0.1,"harassment/threatening":0.1,"hate":0.1,"hate/threatening":0.1,"self-harm":0.1,"self-harm/intent":0.1,"self-harm/instructions":0.1,"sexual":0.1,"sexual/minors":0.1,"violence":0.1,"violence/graphic":0.1,"illicit":0.8,"illicit/violent":0.3}}]}
        """
        let result = try JSONDecoder().decode(ModerationsResult.self, from: Data(json.utf8))
        XCTAssertEqual(result.results[0].categories.illicit, true)
        XCTAssertEqual(result.results[0].categories.illicitViolent, false)
        XCTAssertEqual(result.results[0].categoryScores.illicit, 0.8)
        XCTAssertEqual(result.results[0].categoryScores.illicitViolent, 0.3)
    }

    func testModerationsIteratorSkipsMissingIllicitCategories() {
        let categories = ModerationsResult.Moderation.Categories(harassment: false, harassmentThreatening: false, hate: false, hateThreatening: false, selfHarm: false, selfHarmIntent: false, selfHarmInstructions: false, sexual: false, sexualMinors: false, violence: false, violenceGraphic: false, illicit: nil, illicitViolent: nil)
        let flagNames = categories.map { $0.0 }
        XCTAssertEqual(flagNames.count, 11)
        XCTAssertFalse(flagNames.contains("illicit"))
        XCTAssertFalse(flagNames.contains("illicit/violent"))

        let categoryScores = ModerationsResult.Moderation.CategoryScores(harassment: 0.1, harassmentThreatening: 0.1, hate: 0.1, hateThreatening: 0.1, selfHarm: 0.1, selfHarmIntent: 0.1, selfHarmInstructions: 0.1, sexual: 0.1, sexualMinors: 0.1, violence: 0.1, violenceGraphic: 0.1, illicit: nil, illicitViolent: nil)
        let scoreNames = categoryScores.map { $0.0 }
        XCTAssertEqual(scoreNames.count, 11)
        XCTAssertFalse(scoreNames.contains("illicit"))
        XCTAssertFalse(scoreNames.contains("illicit/violent"))
    }

    func testModerationsDecodesNullIllicitCategories() throws {
        let json = """
        {"id":"modr-1","model":"omni-moderation-latest","results":[{"flagged":false,
        "categories":{"harassment":false,"harassment/threatening":false,"hate":false,"hate/threatening":false,"self-harm":false,"self-harm/intent":false,"self-harm/instructions":false,"sexual":false,"sexual/minors":false,"violence":false,"violence/graphic":false,"illicit":null,"illicit/violent":null},
        "category_scores":{"harassment":0.1,"harassment/threatening":0.1,"hate":0.1,"hate/threatening":0.1,"self-harm":0.1,"self-harm/intent":0.1,"self-harm/instructions":0.1,"sexual":0.1,"sexual/minors":0.1,"violence":0.1,"violence/graphic":0.1,"illicit":null,"illicit/violent":null}}]}
        """
        let result = try JSONDecoder().decode(ModerationsResult.self, from: Data(json.utf8))
        XCTAssertNil(result.results[0].categories.illicit)
        XCTAssertNil(result.results[0].categories.illicitViolent)
        XCTAssertNil(result.results[0].categoryScores.illicit)
        XCTAssertNil(result.results[0].categoryScores.illicitViolent)
        XCTAssertEqual(result.results[0].categories.map { $0.0 }.count, 11)
    }

    func testModerationsError() async throws {
        let query = ModerationsQuery(input: "Hello, world!")
        let inError = APIError(message: "foo", type: "bar", param: "baz", code: "100")
        self.stub(error: inError)
        
        let apiError: APIError = try await XCTExpectError { try await openAI.moderations(query: query) }
        XCTAssertEqual(inError, apiError)
    }
    
    func testAudioSpeechDoesNotNormalize() async throws {
        let query = AudioSpeechQuery(model: .tts_1, input: "Hello, world!", voice: .alloy, responseFormat: .mp3, speed: 2.0)

        XCTAssertEqual(query.speed, 2.0)
    }

    func testAudioSpeechNormalizeDefaultSpeed() async throws {
        let query = AudioSpeechQuery(model: .tts_1, input: "Hello, world!", voice: .alloy, responseFormat: .mp3)

        XCTAssertEqual(query.speed, 1.0)
    }

    func testAudioSpeechNormalizeLow() async throws {
        let query = AudioSpeechQuery(model: .tts_1, input: "Hello, world!", voice: .alloy, responseFormat: .mp3, speed: 0.0)

        XCTAssertEqual(query.speed, 0.25)
    }

    func testAudioSpeechNormalizeHigh() async throws {
        let query = AudioSpeechQuery(model: .tts_1, input: "Hello, world!", voice: .alloy, responseFormat: .mp3, speed: 10.0)

        XCTAssertEqual(query.speed, 4.0)
    }
    
    func testAudioCreateSpeech() async throws {
        let query = AudioSpeechQuery(model: .tts_1, input: "Hello, world!", voice: .alloy)
        let data = Data(repeating: 11, count: 11)
        urlSession.dataTask = .successful(with: data)
        let response = try await openAI.audioCreateSpeech(query: query)
        XCTAssertEqual(response.audio, data)
    }

    func testAudioSpeechError() async throws {
        let query = AudioSpeechQuery(model: .tts_1, input: "Hello, world!", voice: .alloy, responseFormat: .mp3, speed: 1.0)
        let inError = APIError(message: "foo", type: "bar", param: "baz", code: "100")
        self.stub(error: inError)
        
        let apiError: APIError = try await XCTExpectError { try await openAI.audioCreateSpeech(query: query) }
        XCTAssertEqual(inError, apiError)
    }
    
    func testAudioSpeechErrorStatus() async throws {
        let query = AudioSpeechQuery(model: .tts_1, input: "Hello, world!", voice: .alloy)
        let body = Data(#"{"error": {"message": "Invalid voice", "type": "invalid_request_error", "param": "voice", "code": null}}"#.utf8)
        urlSession.dataTask = .errorResponse(statusCode: 400, data: body)

        let error: APIErrorResponse = try await XCTExpectError { try await openAI.audioCreateSpeech(query: query) }
        XCTAssertEqual(error.error.message, "Invalid voice")
    }

    func testAudioTranscriptions() async throws {
        let data = Data()
        let query = AudioTranscriptionQuery(file: data, fileType: .m4a, model: .whisper_1)
        let transcriptionResult = AudioTranscriptionResult(text: "Hello, world!")
        try self.stub(result: transcriptionResult)
        
        let result = try await openAI.audioTranscriptions(query: query)
        XCTAssertEqual(result, transcriptionResult)
    }

    func testVerboseJsonAudioTranscriptions() async throws {
        let data = Data()
        let query = AudioTranscriptionQuery(file: data, fileType: .m4a, model: .whisper_1, responseFormat: .verboseJson)

        let transcriptionResult = AudioTranscriptionVerboseResult(
            language: "english",
            duration: 3.759999990463257,
            text: "This is a test.",
            segments: [.init(
                id: 0,
                seek: 0,
                start: 0,
                end: 3.759999990463257,
                text: " This is a test.",
                tokens: [50364, 639, 307, 257, 1500, 13, 50552],
                temperature: 0,
                avgLogprob: -0.5153926610946655,
                compressionRatio: 0.7142857313156128,
                noSpeechProb: 0.08552933484315872
            )]
        )

        try self.stub(result: transcriptionResult)

        let result = try await openAI.audioTranscriptionsVerbose(query: query)
        XCTAssertEqual(result, transcriptionResult)
    }

    func testAudioTranscriptionsError() async throws {
        let data = Data()
        let query = AudioTranscriptionQuery(file: data, fileType: .m4a, model: .whisper_1)
        let inError = APIError(message: "foo", type: "bar", param: "baz", code: "100")
        self.stub(error: inError)
        
        let apiError: APIError = try await XCTExpectError { try await openAI.audioTranscriptions(query: query) }
        XCTAssertEqual(inError, apiError)
    }
    
    func testAudioTranslations() async throws {
        let data = Data()
        let query = AudioTranslationQuery(file: data, fileType: .m4a, model: .whisper_1)
        let transcriptionResult = AudioTranslationResult(text: "Hello, world!")
        try self.stub(result: transcriptionResult)
        
        let result = try await openAI.audioTranslations(query: query)
        XCTAssertEqual(result, transcriptionResult)
    }
    
    func testAudioTranslationsError() async throws {
        let data = Data()
        let query = AudioTranslationQuery(file: data, fileType: .m4a, model: .whisper_1)
        let inError = APIError(message: "foo", type: "bar", param: "baz", code: "100")
        self.stub(error: inError)
        
        let apiError: APIError = try await XCTExpectError { try await openAI.audioTranslations(query: query) }
        XCTAssertEqual(inError, apiError)
    }
    
    func testAudioTranslationSendsResponseFormatRawValue() {
        let query = AudioTranslationQuery(file: Data(), fileType: .m4a, model: .whisper_1, responseFormat: .verboseJson)

        let body = query.encode(boundary: "boundary")

        XCTAssertEqual(formField("response_format", in: body, boundary: "boundary"), "verbose_json")
    }

    func testImageVariationSendsResponseFormatField() {
        let query = ImageVariationsQuery(image: Data(), responseFormat: .b64_json)

        let body = query.encode(boundary: "boundary")

        XCTAssertEqual(formField("response_format", in: body, boundary: "boundary"), "b64_json")
        XCTAssertNil(formField("responseFormat", in: body, boundary: "boundary"))
    }

    func testSimilarity_Similar() {
        let vector1 = [0.213123, 0.3214124, 0.1414124, 0.3214521251, 0.213123, 0.3214124, 0.1414124, 0.3214521251, 0.213123, 0.3214124, 0.1414124, 0.3214521251, 0.213123, 0.3214124, 0.1414124, 0.3214521251, 0.213123, 0.3214124, 0.1414124, 0.3214521251]
        let vector2 = [0.213123, 0.3214124, 0.1414124, 0.3214521251, 0.213123, 0.3214124, 0.1414124, 0.3214521251, 0.213123, 0.3214124, 0.1414124, 0.3214521251, 0.213123, 0.3214124, 0.1414124, 0.3214521251, 0.213123, 0.3214124, 0.1414124, 0.3214521251]
        let similarity = Vector.cosineSimilarity(a: vector1, b: vector2)
        XCTAssertEqual(similarity, 1.0, accuracy: 0.000001)
    }

    func testSimilarity_NotSimilar() {
        let vector1 = [0.213123, 0.3214124, 0.421412, 0.3214521251, 0.412412, 0.3214124, 0.1414124, 0.3214521251, 0.213123, 0.3214124, 0.1414124, 0.4214214, 0.213123, 0.3214124, 0.1414124, 0.3214521251, 0.213123, 0.3214124, 0.1414124, 0.3214521251]
        let vector2 = [0.213123, 0.3214124, 0.1414124, 0.3214521251, 0.213123, 0.3214124, 0.1414124, 0.3214521251, 0.213123, 0.511515, 0.1414124, 0.3214521251, 0.213123, 0.3214124, 0.1414124, 0.3214521251, 0.213123, 0.3214124, 0.1414124, 0.3213213]
        let similarity = Vector.cosineSimilarity(a: vector1, b: vector2)
        XCTAssertEqual(similarity, 0.9510201910206734, accuracy: 0.000001)
    }
    
    func testJSONRequestCreation() throws {
        let configuration = OpenAI.Configuration(token: "foo", organizationIdentifier: "bar", timeoutInterval: 14)
        let completionQuery = ChatQuery(messages: [.user(.init(content: .string("how are you?")))], model: .gpt3_5Turbo_16k)
        let jsonRequest = JSONRequest<ChatResult>(body: completionQuery, url: URL(string: "http://google.com")!)
        let urlRequest = try jsonRequest.build(configuration: configuration)
        
        XCTAssertEqual(urlRequest.value(forHTTPHeaderField: "Authorization"), "Bearer \(configuration.token!)")
        XCTAssertEqual(urlRequest.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(urlRequest.value(forHTTPHeaderField: "OpenAI-Organization"), configuration.organizationIdentifier)
        XCTAssertEqual(urlRequest.timeoutInterval, configuration.timeoutInterval)
    }
    
    func testMultipartRequestCreation() throws {
        let configuration = OpenAI.Configuration(token: "foo", organizationIdentifier: "bar", timeoutInterval: 14)
        let completionQuery = AudioTranslationQuery(file: Data(), fileType: .mp3, model: .whisper_1)
        let multipartFormDataRequest = MultipartFormDataRequest<ChatResult>(body: completionQuery, url: URL(string: "http://google.com")!)
        let urlRequest = try multipartFormDataRequest.build(configuration: configuration)
        
        XCTAssertEqual(urlRequest.value(forHTTPHeaderField: "Authorization"), "Bearer \(configuration.token!)")
        XCTAssertEqual(urlRequest.value(forHTTPHeaderField: "OpenAI-Organization"), configuration.organizationIdentifier)
        XCTAssertEqual(urlRequest.timeoutInterval, configuration.timeoutInterval)
    }
    
    func testAssistantRequestCreationSetsHeader() throws {
        let configuration = OpenAI.Configuration(token: "foo", organizationIdentifier: "bar", timeoutInterval: 14)
        let jsonRequest = AssistantsRequest<AssistantResult>.jsonRequest(
            urlBuilder: DefaultURLBuilder(configuration: configuration, path: .Assistants.assistants.stringValue),
            body: assistantsQuery()
        )
        let urlRequest = try jsonRequest.build(configuration: configuration)
        XCTAssertEqual(urlRequest.value(forHTTPHeaderField: "OpenAI-Beta"), "assistants=v2")
    }

    func testAssistantsRequestAddsAfterQueryItem() throws {
        let configuration = OpenAI.Configuration(token: "foo", organizationIdentifier: "bar", timeoutInterval: 14)
        let openAI = OpenAI(configuration: configuration)

        let urlRequest = try openAI.makeAssistantsRequest("asst_123").build(configuration: configuration)
        XCTAssertEqual(urlRequest.url?.path, "/v1/assistants")
        XCTAssertEqual(urlRequest.url?.query, "after=asst_123")

        let firstPageRequest = try openAI.makeAssistantsRequest(nil).build(configuration: configuration)
        XCTAssertNil(firstPageRequest.url?.query)
    }

    func testCustomHeadersOverrideDefault() throws {
        let configuration = OpenAI.Configuration(token: "foo", organizationIdentifier: "bar", timeoutInterval: 14, customHeaders: ["Authorization": "auth", "Content-Type": "ctype", "OpenAI-Organization": "org"])
        let completionQuery = ChatQuery(messages: [.user(.init(content: .string("how are you?")))], model: .gpt3_5Turbo_16k)
        let jsonRequest = JSONRequest<ChatResult>(body: completionQuery, url: URL(string: "http://google.com")!)
        let urlRequest = try jsonRequest.build(configuration: configuration)
        
        XCTAssertEqual(urlRequest.value(forHTTPHeaderField: "Authorization"), "auth")
        XCTAssertEqual(urlRequest.value(forHTTPHeaderField: "Content-Type"), "ctype")
        XCTAssertEqual(urlRequest.value(forHTTPHeaderField: "OpenAI-Organization"), "org")
    }
    
    func testDefaultHostURLBuilt() {
        let configuration = OpenAI.Configuration(token: "foo", organizationIdentifier: "bar", timeoutInterval: 14)
        let openAI = OpenAI(configuration: configuration, session: self.urlSession, streamingSessionFactory: MockStreamingSessionFactory())
        let chatsURL = openAI.buildURL(path: .chats)
        XCTAssertEqual(chatsURL, URL(string: "https://api.openai.com:443/v1/chat/completions"))
    }
    
    func testDefaultHostURLBuiltWithCustomBasePath() {
        let configuration = OpenAI.Configuration(token: "foo", organizationIdentifier: "bar", basePath: "/api/v9527", timeoutInterval: 14)
        let openAI = OpenAI(configuration: configuration, session: self.urlSession, streamingSessionFactory: MockStreamingSessionFactory())
        let chatsURL = openAI.buildURL(path: .chats)
        XCTAssertEqual(chatsURL, URL(string: "https://api.openai.com:443/api/v9527/chat/completions"))
    }
    
    func testCustomURLBuiltWithPredefinedPath() {
        let configuration = OpenAI.Configuration(token: "foo", organizationIdentifier: "bar", host: "my.host.com", timeoutInterval: 14)
        let openAI = OpenAI(configuration: configuration, session: self.urlSession, streamingSessionFactory: MockStreamingSessionFactory())
        let chatsURL = openAI.buildURL(path: .chats)
        XCTAssertEqual(chatsURL, URL(string: "https://my.host.com:443/v1/chat/completions"))
    }
    
    func testCustomURLBuiltWithCustomPath() {
        let configuration = OpenAI.Configuration(
            token: "foo",
            organizationIdentifier: "bar",
            host: "bizbaz.com",
            timeoutInterval: 14
        )
        let openAI = OpenAI(configuration: configuration, session: URLSessionMock(), streamingSessionFactory: MockStreamingSessionFactory())
        XCTAssertEqual(openAI.buildURL(path: "foo"), URL(string: "https://bizbaz.com:443/v1/foo"))
    }
    
    func testCustomURLBuiltWithCustomBasePath() {
        let configuration = OpenAI.Configuration(
            token: "foo",
            organizationIdentifier: "bar",
            host: "bizbaz.com",
            basePath: "/openai",
            timeoutInterval: 14
        )
        let openAI = OpenAI(configuration: configuration, session: URLSessionMock(), streamingSessionFactory: MockStreamingSessionFactory())
        XCTAssertEqual(openAI.buildURL(path: "foo"), URL(string:"https://bizbaz.com:443/openai/foo"))
    }
    
    func testCustomURLBuiltWithCustomBasePathWithTrailingSlash() {
        let configuration = OpenAI.Configuration(
            token: "foo",
            organizationIdentifier: "bar",
            host: "bizbaz.com",
            basePath: "/openai/",
            timeoutInterval: 14
        )
        let openAI = OpenAI(configuration: configuration, session: URLSessionMock(), streamingSessionFactory: MockStreamingSessionFactory())
        XCTAssertEqual(openAI.buildURL(path: "/foo"), URL(string: "https://bizbaz.com:443/openai/foo"))
    }
    
    func testAssistantCreateQuery() async throws {
        let query = assistantsQuery()
        let expectedResult = AssistantResult.makeMock()
        try self.stub(result: expectedResult)

        let result = try await openAI.assistantCreate(query: query)
        XCTAssertEqual(result, expectedResult)
    }

    func testAssistantCreateQueryError() async throws {
        let query = assistantsQuery()

        let inError = APIError(message: "foo", type: "bar", param: "baz", code: "100")
        self.stub(error: inError)

        let apiError: APIError = try await XCTExpectError { try await openAI.assistantCreate(query: query) }
        XCTAssertEqual(inError, apiError)
    }

    func testListAssistantQuery() async throws {
        let expectedAssistant = AssistantResult.makeMock()
        let expectedResult = AssistantsResult(data: [expectedAssistant], firstId: expectedAssistant.id, lastId: expectedAssistant.id, hasMore: false)
        try self.stub(result: expectedResult)

        let result = try await openAI.assistants()
        XCTAssertEqual(result, expectedResult)
    }

    func testListAssistantQueryError() async throws {
        let inError = APIError(message: "foo", type: "bar", param: "baz", code: "100")
        self.stub(error: inError)

        let apiError: APIError = try await XCTExpectError { try await openAI.assistants() }
        XCTAssertEqual(inError, apiError)
    }
    
    func testAssistantModifyQuery() async throws {
        let query = assistantsQuery()
        let expectedResult = AssistantResult.makeMock()
        try self.stub(result: expectedResult)
        
        let result = try await openAI.assistantModify(query: query, assistantId: "asst_9876")
        XCTAssertEqual(result, expectedResult)
    }
    
    func testAssistantModifyQueryError() async throws {
        let query = assistantsQuery()
        let inError = APIError(message: "foo", type: "bar", param: "baz", code: "100")
        self.stub(error: inError)
        
        let apiError: APIError = try await XCTExpectError { try await openAI.assistantModify(query: query, assistantId: "asst_9876") }
        XCTAssertEqual(inError, apiError)
    }

    func testThreadsQuery() async throws {
        let query = ThreadsQuery(messages: [ChatQuery.ChatCompletionMessageParam(role: .user, content: "Hello, What is AI?")!])
        let expectedResult = ThreadsResult(id: "thread_1234")
        try self.stub(result: expectedResult)

        let result = try await openAI.threads(query: query)
        XCTAssertEqual(result, expectedResult)
    }

    func testThreadsQueryError() async throws {
        let query = ThreadsQuery(messages: [ChatQuery.ChatCompletionMessageParam(role: .user, content: "Hello, What is AI?")!])

        let inError = APIError(message: "foo", type: "bar", param: "baz", code: "100")
        self.stub(error: inError)

        let apiError: APIError = try await XCTExpectError { try await openAI.threads(query: query) }
        XCTAssertEqual(inError, apiError)
    }
    
    func testThreadRunQuery() async throws {
        let query = ThreadRunQuery(assistantId: "asst_7654321", thread: .init(messages: [ChatQuery.ChatCompletionMessageParam(role: .user, content: "Hello, What is AI?")!]))
        let expectedResult = RunResult(id: "run_1234", threadId: "thread_1234", status: .completed, requiredAction: nil)
        try self.stub(result: expectedResult)
        
        let result = try await openAI.threadRun(query: query)
        XCTAssertEqual(result, expectedResult)
    }

    func testThreadRunQueryError() async throws {
        let query = ThreadRunQuery(assistantId: "asst_7654321", thread: .init(messages: [ChatQuery.ChatCompletionMessageParam(role: .user, content: "Hello, What is AI?")!]))
        let inError = APIError(message: "foo", type: "bar", param: "baz", code: "100")
        self.stub(error: inError)
        
        let apiError: APIError = try await XCTExpectError { try await openAI.threadRun(query: query) }
        XCTAssertEqual(inError, apiError)
    }
    
    func testRunsQuery() async throws {
        let query = RunsQuery(assistantId: "asst_7654321")
        let expectedResult = RunResult(id: "run_1234", threadId: "thread_1234", status: .completed, requiredAction: nil)
        try self.stub(result: expectedResult)

        let result = try await openAI.runs(threadId: "thread_1234", query: query)
        XCTAssertEqual(result, expectedResult)
    }

    func testRunsQueryError() async throws {
        let query = RunsQuery(assistantId: "asst_7654321")
        let inError = APIError(message: "foo", type: "bar", param: "baz", code: "100")
        self.stub(error: inError)

        let apiError: APIError = try await XCTExpectError { try await openAI.runs(threadId: "thread_1234", query: query) }
        XCTAssertEqual(inError, apiError)
    }

    func testRunRetrieveQuery() async throws {
        let expectedResult = RunResult(id: "run_1234", threadId: "thread_1234", status: .inProgress, requiredAction: nil)
        try self.stub(result: expectedResult)

        let result = try await openAI.runRetrieve(threadId: "thread_1234", runId: "run_1234")
        XCTAssertEqual(result, expectedResult)
    }

    func testRunRetrieveQueryError() async throws {
        let inError = APIError(message: "foo", type: "bar", param: "baz", code: "100")
        self.stub(error: inError)

        let apiError: APIError = try await XCTExpectError { try await openAI.runRetrieve(threadId: "thread_1234", runId: "run_1234") }
        XCTAssertEqual(inError, apiError)
    }
    
    func testRunRetrieveStepsQuery() async throws {
        let expectedResult = RunRetrieveStepsResult(data: [.init(id: "step_1234", stepDetails: .init(toolCalls: [.init(id: "tool_456", type: .fileSearch, codeInterpreter: nil, function: nil)]))])
        try self.stub(result: expectedResult)
        
        let result = try await openAI.runRetrieveSteps(threadId: "thread_1234", runId: "run_1234")
        XCTAssertEqual(result, expectedResult)
    }
    
    func testRunRetreiveStepsQueryError() async throws {
        let inError = APIError(message: "foo", type: "bar", param: "baz", code: "100")
        self.stub(error: inError)
        
        let apiError: APIError = try await XCTExpectError { try await openAI.runRetrieveSteps(threadId: "thread_1234", runId: "run_1234") }
        XCTAssertEqual(inError, apiError)
    }
    
    func testRunSubmitToolOutputsQuery() async throws {
        let query = RunToolOutputsQuery(toolOutputs: [.init(toolCallId: "call_123", output: "Success")])
        let expectedResult = RunResult(id: "run_123", threadId: "thread_456", status: .inProgress, requiredAction: nil)
        try self.stub(result: expectedResult)
        
        let result = try await openAI.runSubmitToolOutputs(threadId: "thread_456", runId: "run_123", query: query)
        XCTAssertEqual(result, expectedResult)
    }
    
    func testRunSubmitToolOutputsQueryError() async throws {
        let query = RunToolOutputsQuery(toolOutputs: [.init(toolCallId: "call_123", output: "Success")])
        let inError = APIError(message: "foo", type: "bar", param: "baz", code: "100")
        self.stub(error: inError)
        
        let apiError: APIError = try await XCTExpectError { try await openAI.runSubmitToolOutputs(threadId: "thread_456", runId: "run_123", query: query) }
        XCTAssertEqual(inError, apiError)
    }
    
    func testThreadAddMessageQuery() async throws {
        let query = MessageQuery(role: .user, content: "Hello, What is AI?", fileIds: ["file_123"])
        let expectedResult = ThreadAddMessageResult(id: "message_1234")
        try self.stub(result: expectedResult)
        
        let result = try await openAI.threadsAddMessage(threadId: "thread_1234", query: query)
        XCTAssertEqual(result, expectedResult)
    }
    
    func testThreadAddMessageQueryError() async throws {
        let query = MessageQuery(role: .user, content: "Hello, What is AI?", fileIds: ["file_123"])
        let inError = APIError(message: "foo", type: "bar", param: "baz", code: "100")
        self.stub(error: inError)
        
        let apiError: APIError = try await XCTExpectError { try await openAI.threadsAddMessage(threadId: "thread_1234", query: query) }
        XCTAssertEqual(inError, apiError)
    }

    func testThreadsMessageQuery() async throws {
        let expectedResult = ThreadsMessagesResult(data: [ThreadsMessagesResult.ThreadsMessage(id: "thread_1234", role: ChatQuery.ChatCompletionMessageParam.Role.user, content: [ThreadsMessagesResult.ThreadsMessage.ThreadsMessageContent(type: .text, text: ThreadsMessagesResult.ThreadsMessage.ThreadsMessageContent.ThreadsMessageContentText(value: "Hello, What is AI?"), imageFile: nil)])])
        try self.stub(result: expectedResult)

        let result = try await openAI.threadsMessages(threadId: "thread_1234")
        XCTAssertEqual(result, expectedResult)
    }

    func testThreadsMessageQueryError() async throws {
        let inError = APIError(message: "foo", type: "bar", param: "baz", code: "100")
        self.stub(error: inError)

        let apiError: APIError = try await XCTExpectError { try await openAI.threadsMessages(threadId: "thread_1234") }
        XCTAssertEqual(inError, apiError)
    }

    // Exercises the deprecated `files(query:)` and `FilesQuery`; marked deprecated itself so they don't warn.
    @available(*, deprecated)
    func testFilesQuery() async throws {
        let data = try XCTUnwrap("{\"test\":\"data\"}".data(using: .utf8))
        let query = FilesQuery(purpose: "assistant", file: data, fileName: "test.json", contentType: "application/json")
        let expectedResult = FilesResult(id: "file_1234", name: "test.json")
        try self.stub(result: expectedResult)
        
        let result = try await openAI.files(query: query)
        XCTAssertEqual(result, expectedResult)
    }
    
    // Exercises the deprecated `files(query:)`; marked deprecated itself so the call doesn't warn.
    @available(*, deprecated)
    func testFilesQueryError() async throws {
        let data = try XCTUnwrap("{\"test\":\"data\"}".data(using: .utf8))
        let query = CreateFileQuery(purpose: "assistant", file: data, fileName: "test.json", contentType: "application/json")
        let inError = APIError(message: "foo", type: "bar", param: "baz", code: "100")
        self.stub(error: inError)
        
        let apiError: APIError = try await XCTExpectError { try await openAI.files(query: query) }
        XCTAssertEqual(inError, apiError)
    }
    
    func testCustomRunsURLBuilt() {
        let configuration = OpenAI.Configuration(token: "foo", organizationIdentifier: "bar", host: "my.host.com", timeoutInterval: 14)
        let openAI = OpenAI(configuration: configuration, session: self.urlSession, streamingSessionFactory: MockStreamingSessionFactory())
        let completionsURL = openAI.buildRunsURL(path: APIPath.Assistants.runs.stringValue, threadId: "thread_4321")
        XCTAssertEqual(completionsURL, URL(string: "https://my.host.com:443/v1/threads/thread_4321/runs"))
    }

    func testCustomRunsRetrieveURLBuilt() {
        let configuration = OpenAI.Configuration(token: "foo", organizationIdentifier: "bar", host: "my.host.com", timeoutInterval: 14)
        let openAI = OpenAI(configuration: configuration, session: self.urlSession, streamingSessionFactory: MockStreamingSessionFactory())
        let completionsURL = openAI.buildRunRetrieveURL(path: APIPath.Assistants.runRetrieve.stringValue, threadId: "thread_4321", runId: "run_1234")
        XCTAssertEqual(completionsURL, URL(string: "https://my.host.com:443/v1/threads/thread_4321/runs/run_1234"))
    }

    func testCustomRunRetrieveStepsURLBuilt() {
        let configuration = OpenAI.Configuration(token: "foo", organizationIdentifier: "bar", host: "my.host.com", timeoutInterval: 14)
        let openAI = OpenAI(configuration: configuration, session: self.urlSession, streamingSessionFactory: MockStreamingSessionFactory())
        let completionsURL = openAI.buildRunRetrieveURL(path: APIPath.Assistants.runRetrieveSteps.stringValue, threadId: "thread_4321", runId: "run_1234")
        XCTAssertEqual(completionsURL, URL(string: "https://my.host.com:443/v1/threads/thread_4321/runs/run_1234/steps"))
    }
    
    @MainActor
    func testCancelRequest() async throws {
        try stub(result: makeChatResult())
        
        let task = Task {
            try await openAI.chats(query: makeChatQuery())
        }
        
        task.cancel()
        _ = try await task.value
        XCTAssertTrue(urlSession.dataTaskIsCancelled)
    }
    
    private func assistantsQuery() -> AssistantsQuery {
        .makeMock()
    }
    
    private func makeChatQuery() -> ChatQuery {
        .init(messages: [
            .system(.init(content: .textContent("You are Librarian-GPT. You know everything about the books."))),
            .user(.init(content: .string("Who wrote Harry Potter?")))
        ], model: .gpt3_5Turbo)
    }
    
    private func formField(_ name: String, in body: Data, boundary: String) -> String? {
        let header = "Content-Disposition: form-data; name=\"\(name)\"\r\n\r\n"
        return String(decoding: body, as: UTF8.self)
            .components(separatedBy: "--\(boundary)")
            .compactMap { part in
                part.range(of: header).map { part[$0.upperBound...].trimmingCharacters(in: .newlines) }
            }
            .first
    }

    private func makeChatResult() -> ChatResult {
        .mock
    }
}

extension OpenAITests {
    
    func stub(error: Error) {
        let error = APIError(message: "foo", type: "bar", param: "baz", code: "100")
        let task = DataTaskMock.failed(with: error)
        self.urlSession.dataTask = task
    }
    
    func stub(result: Codable) throws {
        let encoder = JSONEncoder()
        let data = try encoder.encode(result)
        let task = DataTaskMock.successful(with: data)
        self.urlSession.dataTask = task
    }
}

extension OpenAITests {
    
    enum TypeError: Error {
        case unexpectedResult(String)
        case typeMismatch(String)
    }
    
    func XCTExpectError<ErrorType: Error>(execute: () async throws -> Sendable) async throws -> ErrorType {
        do {
            let result = try await execute()
            throw TypeError.unexpectedResult("Error expected, but result is returned \(result)")
        } catch {
            guard let apiError = error as? ErrorType else {
                throw TypeError.typeMismatch("Expected APIError, got instead: \(error)")
            }
            return apiError
        }
    }
}
