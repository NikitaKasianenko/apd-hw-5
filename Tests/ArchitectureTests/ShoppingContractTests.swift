import Foundation
import XCTest
import CartDomain
import CatalogData
import ShoppingApp

final class ShoppingContractTests: XCTestCase {
    private let apple = Product(id: "apple", name: "Apple", priceCents: 125)
    private let tea = Product(id: "tea", name: "Tea", priceCents: 340)

    func testCartDecrementsAndReaddedLineGoesLast() throws {
        var cart = Cart()
        try cart.add(apple)
        try cart.add(tea)
        try cart.add(apple)
        XCTAssertEqual(try cart.subtotalCents(), 590)

        try cart.remove(id: apple.id)
        XCTAssertEqual(cart.lines.map(\.quantity), [1, 1])
        try cart.remove(id: apple.id)
        XCTAssertThrowsError(try cart.remove(id: apple.id)) {
            XCTAssertEqual($0 as? CartError, .unknownProduct)
        }
        XCTAssertEqual(cart.lines.map(\.product), [tea])
        try cart.add(apple)
        XCTAssertEqual(cart.lines.map(\.product), [tea, apple])
    }

    func testInvalidProductsLeaveCartUnchanged() throws {
        var cart = Cart()
        try cart.add(apple)
        let invalid = [
            Product(id: "", name: "Pear", priceCents: 1),
            Product(id: "pear", name: "", priceCents: 1),
            Product(id: "pear", name: "Pear", priceCents: -1),
            Product(id: apple.id, name: apple.name, priceCents: apple.priceCents + 1)
        ]
        for product in invalid {
            XCTAssertThrowsError(try cart.add(product)) {
                XCTAssertEqual($0 as? CartError, .invalidProduct)
            }
            XCTAssertEqual(cart.lines, [CartLine(product: apple, quantity: 1)])
        }
        try cart.add(Product(id: "free", name: " ", priceCents: 0))
        XCTAssertEqual(cart.lines.count, 2)
        XCTAssertEqual(try cart.subtotalCents(), 125)
    }

    func testSubtotalDetectsLineAndSumOverflow() throws {
        let expensive = Product(id: "expensive", name: "Expensive", priceCents: Int.max)
        var cart = Cart()
        try cart.add(expensive)
        XCTAssertEqual(try cart.subtotalCents(), Int.max)
        try cart.add(apple)
        XCTAssertThrowsError(try cart.subtotalCents()) {
            XCTAssertEqual($0 as? CartError, .overflow)
        }
        try cart.remove(id: apple.id)
        try cart.add(expensive)
        XCTAssertThrowsError(try cart.subtotalCents()) {
            XCTAssertEqual($0 as? CartError, .overflow)
        }
    }

    func testLocalCatalogPreservesOrderAndOnlyDecodes() throws {
        let invalidForCart = Product(id: "", name: "", priceCents: -1)
        let data = try JSONEncoder().encode([tea, invalidForCart, apple])
        XCTAssertEqual(try LocalCatalog(data: data).load(), [tea, invalidForCart, apple])
        XCTAssertThrowsError(try LocalCatalog(data: Data("{}".utf8)).load()) {
            XCTAssertTrue($0 is DecodingError)
        }
    }

    func testRemoteFetchesOncePerLoadAndPropagatesErrors() throws {
        let valid = try JSONEncoder().encode([apple])
        var calls = 0
        let catalog = RemoteCatalog {
            calls += 1
            switch calls {
            case 1: return valid
            case 2: return Data("not JSON".utf8)
            default: throw TestError.offline
            }
        }
        XCTAssertEqual(try catalog.load(), [apple])
        XCTAssertEqual(calls, 1)
        XCTAssertThrowsError(try catalog.load()) { XCTAssertTrue($0 is DecodingError) }
        XCTAssertEqual(calls, 2)
        XCTAssertThrowsError(try catalog.load()) { XCTAssertEqual($0 as? TestError, .offline) }
        XCTAssertEqual(calls, 3)
    }

    func testShopPublishesLoadingAndPreservesCartAcrossReloads() throws {
        let source = Source()
        let shop = Shop(source: source)
        XCTAssertEqual(shop.catalogState, .idle)
        XCTAssertTrue(shop.cart.lines.isEmpty)
        XCTAssertThrowsError(try shop.add(id: apple.id)) {
            XCTAssertEqual($0 as? CartError, .unknownProduct)
        }

        let duplicate = Product(id: apple.id, name: "Later Apple", priceCents: 150)
        var observedStates: [CatalogState] = []
        source.loadProducts = { [weak shop, apple] in
            observedStates.append(try XCTUnwrap(shop).catalogState)
            switch observedStates.count {
            case 1: return [apple, duplicate]
            case 2: return []
            default: throw TestError.offline
            }
        }

        shop.reload()
        XCTAssertEqual(shop.catalogState, .loaded([apple, duplicate]))
        try shop.add(id: apple.id)
        shop.reload()
        XCTAssertEqual(shop.catalogState, .loaded([]))
        XCTAssertEqual(shop.cart.lines.map(\.product), [apple])
        shop.reload()
        XCTAssertEqual(observedStates, [.loading, .loading, .loading])
        XCTAssertEqual(shop.catalogState, .failed)
        XCTAssertThrowsError(try shop.add(id: apple.id)) {
            XCTAssertEqual($0 as? CartError, .unknownProduct)
        }
        XCTAssertEqual(try shop.cart.subtotalCents(), 125)
        try shop.remove(id: apple.id)
        XCTAssertTrue(shop.cart.lines.isEmpty)
    }

    func testCheckoutCallsStrategyOnceAndChecksDiscountBounds() throws {
        var cart = Cart()
        try cart.add(apple)
        for (discount, total) in [(0, 125), (25, 100), (125, 0)] {
            let strategy = Strategy(discount: discount)
            XCTAssertEqual(try checkoutTotal(cart: cart, strategy: strategy), total)
            XCTAssertEqual(strategy.subtotals, [125])
        }
        for invalid in [-1, 126] {
            let strategy = Strategy(discount: invalid)
            XCTAssertThrowsError(try checkoutTotal(cart: cart, strategy: strategy)) {
                XCTAssertEqual($0 as? CheckoutError, .invalidDiscount)
            }
            XCTAssertEqual(strategy.subtotals, [125])
        }
        try cart.add(Product(id: "large", name: "Large", priceCents: Int.max))
        let unused = Strategy(discount: 0)
        XCTAssertThrowsError(try checkoutTotal(cart: cart, strategy: unused)) {
            XCTAssertEqual($0 as? CartError, .overflow)
        }
        XCTAssertTrue(unused.subtotals.isEmpty)
    }

    private enum TestError: Error { case offline }

    private final class Source: CatalogSource {
        var loadProducts: () throws -> [Product] = { [] }
        func load() throws -> [Product] { try loadProducts() }
    }

    private final class Strategy: DiscountStrategy {
        private let discount: Int
        private(set) var subtotals: [Int] = []

        init(discount: Int) { self.discount = discount }

        func discountCents(for subtotalCents: Int) -> Int {
            subtotals.append(subtotalCents)
            return discount
        }
    }
}
