import Foundation

public struct Product: Equatable, Codable {
    public let id: String
    public let name: String
    public let priceCents: Int
    public init(id: String, name: String, priceCents: Int) {
        self.id = id
        self.name = name
        self.priceCents = priceCents
    }
}
public enum CartError: Error, Equatable { case invalidProduct, unknownProduct, overflow }
public struct CartLine: Equatable {
    public let product: Product
    public let quantity: Int
    public init(product: Product, quantity: Int) {
        self.product = product
        self.quantity = quantity
    }
}
public struct Cart {
    public private(set) var lines: [CartLine] = []
    public init() {}

    public mutating func add(_ product: Product) throws {
        guard !product.id.isEmpty, !product.name.isEmpty, product.priceCents >= 0 else {
            throw CartError.invalidProduct
        }
        guard let index = lines.firstIndex(where: { $0.product.id == product.id }) else {
            lines.append(CartLine(product: product, quantity: 1))
            return
        }
        let line = lines[index]
        guard line.product == product else { throw CartError.invalidProduct }
        let (quantity, overflow) = line.quantity.addingReportingOverflow(1)
        guard !overflow else { throw CartError.overflow }
        lines[index] = CartLine(product: product, quantity: quantity)
    }

    public mutating func remove(id: String) throws {
        guard let index = lines.firstIndex(where: { $0.product.id == id }) else {
            throw CartError.unknownProduct
        }
        let line = lines[index]
        if line.quantity == 1 {
            lines.remove(at: index)
        } else {
            lines[index] = CartLine(product: line.product, quantity: line.quantity - 1)
        }
    }

    public func subtotalCents() throws -> Int {
        var subtotal = 0
        for line in lines {
            let (lineTotal, didOverflow) = line.product.priceCents.multipliedReportingOverflow(by: line.quantity)
            guard !didOverflow else { throw CartError.overflow }
            let (total, subtotalOverflow) = subtotal.addingReportingOverflow(lineTotal)
            guard !subtotalOverflow else { throw CartError.overflow }
            subtotal = total
        }
        return subtotal
    }
}
public protocol DiscountStrategy { func discountCents(for subtotalCents: Int) -> Int }
public enum CheckoutError: Error, Equatable { case invalidDiscount }
public func checkoutTotal(cart: Cart, strategy: any DiscountStrategy) throws -> Int {
    let subtotal = try cart.subtotalCents()
    let discount = strategy.discountCents(for: subtotal)
    guard (0...subtotal).contains(discount) else { throw CheckoutError.invalidDiscount }
    return subtotal - discount
}
