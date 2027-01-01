//
//  URLSessionFactory.swift
//  OpenAI
//
//  Created by Oleksii Nezhyborets on 10.03.2025.
//

import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

protocol URLSessionFactory: Sendable {
    func makeUrlSession(delegate: URLSessionDataDelegateProtocol) -> URLSessionProtocol
}

struct FoundationURLSessionFactory: URLSessionFactory {
    func makeUrlSession(delegate: URLSessionDataDelegateProtocol) -> any URLSessionProtocol {
        let forwarder = URLSessionDataDelegateForwarder(target: delegate)
        return URLSession(configuration: .default, delegate: forwarder, delegateQueue: nil)
    }
}

/// The factory that streams use in production.
func makeDefaultURLSessionFactory() -> URLSessionFactory {
    #if canImport(FoundationNetworking)
    // TEMPORARY WORKAROUND for https://github.com/MacPaw/OpenAI/issues/437
    //
    // On Linux, tearing down a URLSession can crash the process inside FoundationNetworking's `_MultiHandle`,
    // even when its data task was cancelled first. All streams share one session that is never invalidated,
    // so its libcurl multi handle stays alive.
    //
    // Proposed upstream fix: https://github.com/swiftlang/swift-corelibs-foundation/pull/5491
    // Once that fix is verified on every supported Linux runtime, delete LinuxURLSessionFactory.swift and
    // return `FoundationURLSessionFactory()` here too, which restores a dedicated session per stream.
    return LinuxURLSessionFactory.shared
    #else
    return FoundationURLSessionFactory()
    #endif
}
