//
//  BatchResponseLine.swift
//  OpenAI
//

import Foundation

/// The per-line object of the batch output and error files
///
/// The spec has no schema for batch output lines, so this type is hand-written.
///
/// Note that the output line order may not match the input line order. Instead of relying on order to process your
/// results, use the ``customId`` field which will be present in each line of your output file and allow you to map
/// requests in your input to results in your output.
public struct BatchResponseLine: Decodable, Equatable, Sendable {
    /// `nil` when the line has none. Not every OpenAI-compatible provider includes it.
    public let id: String?

    /// A developer-provided per-request id that will be used to match outputs to inputs.
    public let customId: String

    public let response: Response?

    /// For requests that failed with a non-HTTP error, this will contain more information on the cause of the failure.
    public let error: RequestError?

    public init(id: String?, customId: String, response: Response?, error: RequestError?) {
        self.id = id
        self.customId = customId
        self.response = response
        self.error = error
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let parsingOptions = decoder.userInfo[.parsingOptions] as? ParsingOptions ?? []
        self.id = try container.decodeIfPresent(String.self, forKey: .id)
        self.customId = try container.decodeString(forKey: .customId, parsingOptions: parsingOptions)
        self.response = try container.decodeIfPresent(Response.self, forKey: .response)
        self.error = try container.decodeIfPresent(RequestError.self, forKey: .error)
    }

    enum CodingKeys: String, CodingKey {
        case id
        case customId = "custom_id"
        case response
        case error
    }

    public struct Response: Decodable, Equatable, Sendable {
        /// The HTTP status code of the response
        public let statusCode: Int

        /// An unique identifier for the OpenAI API request. Please include this request ID when contacting support.
        public let requestId: String

        /// The JSON body of the response
        ///
        /// ``decodeBody(as:)`` decodes it as a result type.
        public let body: AnyJSONDocument

        /// The parsing options the line was decoded with, which ``decodeBody(as:)`` applies to the body too.
        private let parsingOptions: ParsingOptions

        public init(statusCode: Int, requestId: String, body: AnyJSONDocument, parsingOptions: ParsingOptions = []) {
            self.statusCode = statusCode
            self.requestId = requestId
            self.body = body
            self.parsingOptions = parsingOptions
        }

        public init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            let parsingOptions = decoder.userInfo[.parsingOptions] as? ParsingOptions ?? []
            self.statusCode = try container.decodeInt(forKey: .statusCode, parsingOptions: parsingOptions)
            self.requestId = try container.decodeString(forKey: .requestId, parsingOptions: parsingOptions)
            self.body = try container.decode(AnyJSONDocument.self, forKey: .body)
            self.parsingOptions = parsingOptions
        }

        /// Decodes ``body`` as the result type of the batch's endpoint, such as ``ChatResult`` for
        /// `.chatCompletions` or ``EmbeddingsResult`` for `.embeddings`.
        ///
        /// The body is decoded with the ``ParsingOptions`` the line was decoded with: for lines returned by
        /// ``OpenAI/waitForBatch(id:pollingInterval:timeout:)``, the client's `configuration.parsingOptions`. When the
        /// body is an API error rather than the result type, as in a response with a status code of 400 or above, the
        /// decoded ``APIErrorResponse`` is thrown.
        public func decodeBody<T: Decodable>(as type: T.Type) throws -> T {
            let data = try JSONEncoder().encode(NullPreservingJSON(value: body))
            return try JSONResponseDecoder(parsingOptions: parsingOptions).decodeResponseData(data)
        }

        public static func == (lhs: Response, rhs: Response) -> Bool {
            lhs.statusCode == rhs.statusCode && lhs.requestId == rhs.requestId && lhs.body == rhs.body
        }

        enum CodingKeys: String, CodingKey {
            case statusCode = "status_code"
            case requestId = "request_id"
            case body
        }
    }

    public struct RequestError: Decodable, Equatable, Sendable {
        /// A machine-readable error code.
        public let code: String?

        /// A human-readable error message.
        public let message: String?

        public init(code: String?, message: String?) {
            self.code = code
            self.message = message
        }
    }
}

extension BatchResponseLine {
    /// Decodes the lines of a batch output or error file, skipping blank lines.
    static func decodeLines(from data: Data, parsingOptions: ParsingOptions) throws -> [BatchResponseLine] {
        let decoder = JSONResponseDecoder(parsingOptions: parsingOptions)
        let whitespace: Set<UInt8> = [UInt8(ascii: " "), UInt8(ascii: "\t"), UInt8(ascii: "\r")]
        return try data
            .split(separator: UInt8(ascii: "\n"))
            .filter { line in line.contains { !whitespace.contains($0) } }
            .map { line in try decoder.decodeResponseData(Data(line)) }
    }
}

/// Encodes a JSON value the way `AnyJSONDocument` holds it, writing `null` as `null` and numbers through the
/// encoder's own number handling. `AnyJSONDocument.encode(to:)` writes `null` as `{}`, which the result types fail to
/// decode as their optional fields.
private struct NullPreservingJSON: Encodable {
    let value: any JSONDocument

    func encode(to encoder: any Encoder) throws {
        switch value {
        case let document as AnyJSONDocument:
            try NullPreservingJSON(value: document.value).encode(to: encoder)
        case is JSONNullValue:
            var container = encoder.singleValueContainer()
            try container.encodeNil()
        case let array as [any JSONDocument]:
            var container = encoder.singleValueContainer()
            try container.encode(array.map { NullPreservingJSON(value: $0) })
        case let object as [String: any JSONDocument]:
            var container = encoder.singleValueContainer()
            try container.encode(object.mapValues { NullPreservingJSON(value: $0) })
        default:
            var container = encoder.singleValueContainer()
            try container.encode(value)
        }
    }
}
