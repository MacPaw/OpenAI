//
//  EmbeddingsQueryCodingTests.swift
//  OpenAI
//

// Swift Testing ships with Swift 6 toolchains. The package still supports Swift 5.10, where these tests do not exist.
#if canImport(Testing)
import Testing
import OpenAI
import Foundation

struct EmbeddingsQueryCodingTests {
    @Test(arguments: [
        (EmbeddingsQuery.Input.string("text"), #""text""#),
        (.stringList(["first", "second"]), #"["first","second"]"#),
        (.intList([1, 2]), "[1,2]"),
        (.intMatrix([[1, 2], [3]]), "[[1,2],[3]]"),
        // All list cases encode an empty list the same way. It is decoded as the first of them.
        (.stringList([]), "[]"),
    ])
    func codeInput(input: EmbeddingsQuery.Input, json: String) throws {
        let query = EmbeddingsQuery(input: input, model: .textEmbedding3)
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        
        let encoded = try encoder.encode(query)
        #expect(String(decoding: encoded, as: UTF8.self) == #"{"input":\#(json),"model":"text-embedding-3-small"}"#)
        #expect(try JSONDecoder().decode(EmbeddingsQuery.self, from: encoded).input == input)
    }
    
    @Test func decodingInputOfAnotherTypeThrows() {
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode([EmbeddingsQuery.Input].self, from: Data("[true]".utf8))
        }
    }
}
#endif
