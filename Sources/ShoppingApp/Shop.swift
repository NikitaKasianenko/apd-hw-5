import CartDomain
import CatalogData
public enum CatalogState: Equatable { case idle, loading, loaded([Product]), failed }
public final class Shop {
    private let source: any CatalogSource
    public private(set) var catalogState: CatalogState = .idle
    public private(set) var cart = Cart()

    public init(source: any CatalogSource) {
        self.source = source
    }

    public func reload() {
        catalogState = .loading
        do {
            catalogState = .loaded(try source.load())
        } catch {
            catalogState = .failed
        }
    }

    public func add(id: String) throws {
        guard case let .loaded(products) = catalogState,
              let product = products.first(where: { $0.id == id }) else {
            throw CartError.unknownProduct
        }
        try cart.add(product)
    }

    public func remove(id: String) throws {
        try cart.remove(id: id)
    }
}
