//
//  ListBatchesQuery.swift
//  OpenAI
//

import Foundation

/// Parameters for ``BatchesEndpointProtocol/list(query:completion:)``.
/// https://platform.openai.com/docs/api-reference/batch/list
public struct ListBatchesQuery: Hashable, Sendable {
    /// A cursor for use in pagination. `after` is an object ID that defines your place in the list. For instance, if
    /// you make a list request and receive 100 objects, ending with obj_foo, your subsequent call can include
    /// after=obj_foo in order to fetch the next page of the list.
    public let after: String?

    /// A limit on the number of objects to be returned. Limit can range between 1 and 100, and the default is 20.
    public let limit: Int?

    public init(after: String? = nil, limit: Int? = nil) {
        self.after = after
        self.limit = limit
    }
}
