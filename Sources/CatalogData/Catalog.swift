import Foundation
import CartDomain
public protocol CatalogSource { func load() throws -> [Product] }

private func decodeProducts(_ data: Data) throws -> [Product] {
    try JSONDecoder().decode([Product].self, from: data)
}

public struct LocalCatalog: CatalogSource {
    private let data: Data
    public init(data: Data) { self.data = data }
    public func load() throws -> [Product] { try decodeProducts(data) }
}
public struct RemoteCatalog: CatalogSource {
    private let fetch: () throws -> Data
    public init(fetch: @escaping () throws -> Data) { self.fetch = fetch }
    public func load() throws -> [Product] { try decodeProducts(fetch()) }
}
