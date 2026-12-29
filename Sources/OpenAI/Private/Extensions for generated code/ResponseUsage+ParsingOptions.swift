import Foundation

extension Components.Schemas.ResponseUsage.InputTokensDetailsPayload {
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let options = decoder.userInfo[.parsingOptions] as? ParsingOptions ?? []

        self.init(
            cachedTokens: try container.decodeInt(
                forKey: .cachedTokens,
                parsingOptions: options
            ),
            cacheWriteTokens: try container.decodeInt(
                forKey: .cacheWriteTokens,
                parsingOptions: options
            )
        )
    }
}
