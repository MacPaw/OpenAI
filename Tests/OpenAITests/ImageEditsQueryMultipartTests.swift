//
//  ImageEditsQueryMultipartTests.swift
//  OpenAI
//

import XCTest
@testable import OpenAI

final class ImageEditsQueryMultipartTests: XCTestCase {
    func testSizeAndResponseFormatUseAPIValues() throws {
        let query = ImageEditsQuery(
            images: [.png(Data([0x89, 0x50, 0x4E, 0x47]))],
            prompt: "a white cat",
            quality: .high,
            responseFormat: .b64_json,
            size: ._1024
        )
        let body = String(decoding: query.encode(boundary: "BOUNDARY"), as: UTF8.self)

        XCTAssertEqual(try formField("size", in: body), "1024x1024")
        XCTAssertEqual(try formField("response_format", in: body), "b64_json")
        XCTAssertEqual(try formField("quality", in: body), "high")
    }

    private func formField(_ name: String, in body: String) throws -> String {
        let marker = "name=\"\(name)\"\r\n\r\n"
        let rest = try XCTUnwrap(body.range(of: marker).map { body[$0.upperBound...] }, "missing field \(name)")
        let end = try XCTUnwrap(rest.range(of: "\r\n"), "unterminated field \(name)")
        return String(rest[..<end.lowerBound])
    }
}
