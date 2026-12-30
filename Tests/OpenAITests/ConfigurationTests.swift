//
//  ConfigurationTests.swift
//  OpenAI
//

import XCTest
@testable import OpenAI

final class ConfigurationTests: XCTestCase {

    // MARK: - URLComponents+.swift `/` handling

    func testURLComponentsWithSlashBasePathDoesNotProduceDoubleSlash() {
        let config = OpenAI.Configuration(token: "test", host: "localhost", port: 8000, scheme: "http", basePath: "/")
        let components = URLComponents.components(perConfiguration: config, path: "chat/completions")
        XCTAssertEqual(components.path, "/chat/completions")
        XCTAssertEqual(components.url?.absoluteString, "http://localhost:8000/chat/completions")
    }

    func testURLComponentsWithMultipleSlashBasePathDoesNotProduceDoubleSlash() {
        let config = OpenAI.Configuration(token: "test", host: "localhost", port: 8000, scheme: "http", basePath: "///")
        let components = URLComponents.components(perConfiguration: config, path: "/responses/")
        XCTAssertEqual(components.path, "/responses")
    }

    func testURLComponentsWithEmptyBasePath() {
        let config = OpenAI.Configuration(token: "test", host: "localhost", port: 8000, scheme: "http", basePath: "")
        let components = URLComponents.components(perConfiguration: config, path: "chat/completions")
        XCTAssertEqual(components.path, "/chat/completions")
    }

    func testURLComponentsWithPrefixedBasePathAndTrailingSlash() {
        let config = OpenAI.Configuration(token: "test", host: "example.com", port: 443, scheme: "https", basePath: "/openai/v1/")
        let components = URLComponents.components(perConfiguration: config, path: "/chat/completions")
        XCTAssertEqual(components.path, "/openai/v1/chat/completions")
    }

    func testURLComponentsWithSlashBasePathAndSlashPath() {
        let config = OpenAI.Configuration(token: "test", host: "localhost", port: 8000, scheme: "http", basePath: "/")
        let components = URLComponents.components(perConfiguration: config, path: "/")
        XCTAssertEqual(components.path, "/")
    }

    // MARK: - URL-based Configuration initializers

    func testInitWithHTTPSBaseURLDefaultsToPort443() throws {
        let config = try XCTUnwrap(OpenAI.Configuration(token: "sk-test", baseURL: "https://api.openai.com/v1"))
        XCTAssertEqual(config.token, "sk-test")
        XCTAssertEqual(config.scheme, "https")
        XCTAssertEqual(config.host, "api.openai.com")
        XCTAssertEqual(config.port, 443)
        XCTAssertEqual(config.basePath, "/v1")
    }

    func testInitWithHTTPBaseURLDefaultsToPort80() throws {
        let config = try XCTUnwrap(OpenAI.Configuration(token: nil, baseURL: "http://localhost/v1"))
        XCTAssertNil(config.token)
        XCTAssertEqual(config.scheme, "http")
        XCTAssertEqual(config.host, "localhost")
        XCTAssertEqual(config.port, 80)
        XCTAssertEqual(config.basePath, "/v1")
    }

    func testInitWithURLInstance() throws {
        let url = try XCTUnwrap(URL(string: "http://192.168.1.10:8080/openai/v1/"))
        let config = try XCTUnwrap(
            OpenAI.Configuration(
                token: "sk-test",
                baseURL: url,
                organizationIdentifier: "org-123",
                timeoutInterval: 30.0,
                customHeaders: ["X-Custom": "1"],
                parsingOptions: .relaxed
            )
        )
        XCTAssertEqual(config.token, "sk-test")
        XCTAssertEqual(config.organizationIdentifier, "org-123")
        XCTAssertEqual(config.scheme, "http")
        XCTAssertEqual(config.host, "192.168.1.10")
        XCTAssertEqual(config.port, 8080)
        XCTAssertEqual(config.basePath, "/openai/v1")
        XCTAssertEqual(config.timeoutInterval, 30.0)
        XCTAssertEqual(config.customHeaders, ["X-Custom": "1"])
        XCTAssertEqual(config.parsingOptions, .relaxed)
    }

    func testInitWithRootMountedEndpoints() throws {
        for baseURL in ["http://localhost:8000", "http://localhost:8000/", "http://localhost:8000///"] {
            let config = try XCTUnwrap(OpenAI.Configuration(token: nil, baseURL: baseURL), "Failed for \(baseURL)")
            XCTAssertEqual(config.scheme, "http")
            XCTAssertEqual(config.host, "localhost")
            XCTAssertEqual(config.port, 8000)
            XCTAssertEqual(config.basePath, "")
            let built = URLComponents.components(perConfiguration: config, path: "chat/completions")
            XCTAssertEqual(built.url?.absoluteString, "http://localhost:8000/chat/completions")
        }
    }

    func testInitNormalizesSchemeWhitespaceAndTrailingSlashes() throws {
        let config = try XCTUnwrap(OpenAI.Configuration(token: "sk", baseURL: " \nHTTPS://example.com/v1beta/openai///\t"))
        XCTAssertEqual(config.scheme, "https")
        XCTAssertEqual(config.host, "example.com")
        XCTAssertEqual(config.port, 443)
        XCTAssertEqual(config.basePath, "/v1beta/openai")
    }

    func testInitAcceptsMaximumPort() throws {
        let config = try XCTUnwrap(OpenAI.Configuration(token: "sk", baseURL: "https://example.com:65535/v1"))
        XCTAssertEqual(config.port, 65_535)
    }

    func testInitRejectsInvalidBaseURLs() {
        let invalidURLs = [
            "",
            "   \n\t ",
            "ftp://example.com/v1",
            "example.com/v1",
            "http:example.com/v1",
            "https:/example.com/v1",
            "https://",
            "https://example.com:0/v1",
            "https://example.com:65536/v1",
            "https://example.com:invalid/v1",
            "https://user:password@example.com/v1",
            "https://example.com/v1?key=value",
            "https://example.com/v1#fragment",
        ]

        for baseURL in invalidURLs {
            XCTAssertNil(OpenAI.Configuration(token: "sk", baseURL: baseURL), "Expected nil for \(baseURL)")
        }
    }

    // MARK: - Environment-based Configuration

    func testFromEnvironmentReturnsNilWhenEmpty() {
        XCTAssertNil(OpenAI.Configuration.fromEnvironment([:]))
        XCTAssertNil(OpenAI.Configuration.fromEnvironment(["OPENAI_API_KEY": "  \n\t "]))
    }

    func testFromEnvironmentUsesDefaultOpenAIEndpointWithAPIKey() throws {
        let config = try XCTUnwrap(
            OpenAI.Configuration.fromEnvironment([
                "OPENAI_API_KEY": " sk-env-123 \n",
                "OPENAI_ORG_ID": " org-env ",
            ])
        )
        XCTAssertEqual(config.token, "sk-env-123")
        XCTAssertEqual(config.organizationIdentifier, "org-env")
        XCTAssertEqual(config.scheme, "https")
        XCTAssertEqual(config.host, "api.openai.com")
        XCTAssertEqual(config.port, 443)
        XCTAssertEqual(config.basePath, "/v1")
    }

    func testFromEnvironmentExplicitOrgOverridesEnvOrg() throws {
        let config = try XCTUnwrap(
            OpenAI.Configuration.fromEnvironment(
                ["OPENAI_API_KEY": "sk-env-123", "OPENAI_ORG_ID": "org-env"],
                organizationIdentifier: "org-explicit"
            )
        )
        XCTAssertEqual(config.organizationIdentifier, "org-explicit")
    }

    func testFromEnvironmentSupportsCustomBaseURLWithAndWithoutAPIKey() throws {
        let withKey = try XCTUnwrap(
            OpenAI.Configuration.fromEnvironment([
                "OPENAI_API_KEY": "sk-local",
                "OPENAI_BASE_URL": "http://localhost:8000/",
            ])
        )
        XCTAssertEqual(withKey.token, "sk-local")
        XCTAssertEqual(withKey.scheme, "http")
        XCTAssertEqual(withKey.host, "localhost")
        XCTAssertEqual(withKey.port, 8000)
        XCTAssertEqual(withKey.basePath, "")

        let withoutKey = try XCTUnwrap(
            OpenAI.Configuration.fromEnvironment([
                "OPENAI_BASE_URL": "http://localhost:11434/v1",
            ])
        )
        XCTAssertNil(withoutKey.token)
        XCTAssertEqual(withoutKey.scheme, "http")
        XCTAssertEqual(withoutKey.host, "localhost")
        XCTAssertEqual(withoutKey.port, 11434)
        XCTAssertEqual(withoutKey.basePath, "/v1")
    }

    func testFromEnvironmentRejectsInvalidBaseURLInsteadOfFallingBack() {
        XCTAssertNil(
            OpenAI.Configuration.fromEnvironment([
                "OPENAI_API_KEY": "sk-secret",
                "OPENAI_BASE_URL": "not-a-valid-url",
            ])
        )
    }

    func testFromEnvironmentTreatsWhitespaceBaseURLAsUnset() throws {
        let config = try XCTUnwrap(
            OpenAI.Configuration.fromEnvironment([
                "OPENAI_API_KEY": "sk-env-123",
                "OPENAI_BASE_URL": "   ",
            ])
        )
        XCTAssertEqual(config.host, "api.openai.com")
        XCTAssertEqual(config.basePath, "/v1")
    }
}
